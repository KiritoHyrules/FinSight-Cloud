-- M1 / dataset build. Runs AFTER the load is verified by 10_ingest.sql.
--
-- Features and labels are physically separate: M1_FEATURES carries no objective.
-- The join lives only in M1_EVALUATION, which only fit and evaluation read.
--
-- The build refuses to run once a freeze exists. Rebuilding a frozen dataset would
-- silently invalidate every artifact that points at it, which is worse than failing.

USE ROLE R_BI_ANALYST;
USE WAREHOUSE WH_PC4;
USE DATABASE EXAMEN_G9;
USE SCHEMA DEV_I1;

ALTER SESSION SET QUERY_TAG = 'FINSIGHT_I1_M1_DATASET';

CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I1.M1_BUILD_DATASET()
RETURNS STRING
LANGUAGE SQL
AS
$$
DECLARE
  frozen NUMBER DEFAULT 0;
  row_count NUMBER DEFAULT 0;
BEGIN
  SELECT COUNT(*) INTO :frozen FROM EXAMEN_G9.DEV_I1.M1_FREEZE;
  IF (:frozen > 0) THEN
    RETURN 'REFUSED: a frozen configuration exists. A new dataset needs a new version, not a rebuild.';
  END IF;

  SELECT COUNT(*) INTO :row_count FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS;
  IF (:row_count = 0) THEN
    RETURN 'REFUSED: staging is empty. Load and verify before building the dataset.';
  END IF;

  TRUNCATE TABLE EXAMEN_G9.DEV_I1.M1_FEATURES;
  TRUNCATE TABLE EXAMEN_G9.DEV_I1.M1_LABELS;

  -- Predictor side: months 1..11 only, because month 12 has no observable next month
  -- inside its own cohort. SEGMENT uses only information available at prediction time.
  INSERT INTO EXAMEN_G9.DEV_I1.M1_FEATURES (ID, PERIOD, PREDICTION_MONTH, SAVINGS_LAG0, SEGMENT)
  SELECT ID, PERIOD, MONTH, SAVINGS_INDEX,
         CASE WHEN SAVINGS_INDEX = 0 THEN 'ZERO_SAVINGS' ELSE 'POSITIVE_SAVINGS' END
  FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS
  WHERE MONTH BETWEEN 1 AND 11
    AND SAVINGS_INDEX IS NOT NULL;

  -- Label side: never joined to a scoring input.
  INSERT INTO EXAMEN_G9.DEV_I1.M1_LABELS (ID, PERIOD, TARGET_MONTH, TARGET_SAVINGS)
  SELECT ID, PERIOD, MONTH, SAVINGS_INDEX
  FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS
  WHERE MONTH BETWEEN 2 AND 12
    AND SAVINGS_INDEX IS NOT NULL;

  RETURN 'BUILT: ' || (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I1.M1_FEATURES)::STRING
         || ' feature rows, ' || (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I1.M1_LABELS)::STRING
         || ' label rows.';
END;
$$;

-- The phase grid is data, so selection is data too. A prediction belongs to a phase
-- only when its cohort and its month are both inside that phase's grid; this is what
-- keeps a period-6 month-12 row out of an ORDINAL_B validation window.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I1.M1_EVALUATION AS
SELECT
  f.ID,
  f.PERIOD,
  ph.PROTOCOL_VARIANT,
  ph.PHASE,
  f.PREDICTION_MONTH,
  l.TARGET_MONTH,
  f.SAVINGS_LAG0 AS X,
  l.TARGET_SAVINGS AS Y,
  f.SEGMENT
FROM EXAMEN_G9.DEV_I1.M1_FEATURES f
JOIN EXAMEN_G9.DEV_I1.M1_LABELS l
  ON  l.ID = f.ID
  AND l.PERIOD = f.PERIOD
  AND l.TARGET_MONTH = f.PREDICTION_MONTH + 1
JOIN EXAMEN_G9.DEV_I1.M1_PHASES ph
  ON  ph.PERIOD = TO_NUMBER(SPLIT_PART(f.PERIOD, '_', 2))
  AND f.PREDICTION_MONTH BETWEEN ph.MONTH_FROM AND ph.MONTH_TO;

-- Fit input. TRAIN and VALIDATION only: TEST labels are not reachable from here, so a
-- fit cannot leak them even by accident. The held-out partition is read exclusively by
-- M1_EVALUATE_HOLDOUT, after a freeze exists.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I1.M1_FIT_INPUT AS
SELECT * FROM EXAMEN_G9.DEV_I1.M1_EVALUATION
WHERE PHASE IN ('TRAIN', 'VALIDATION');

-- Effective fit-input drift check, independent of the compressed extract SHA-256.
-- The fit procedure never fingerprints TEST values.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I1.M1_FIT_INPUT_IDENTITY AS
SELECT PROTOCOL_VARIANT,
       TO_VARCHAR(COUNT(*)) || ':' ||
         TO_VARCHAR(HASH_AGG(ID, PERIOD, PHASE, PREDICTION_MONTH, TARGET_MONTH, X, Y, SEGMENT))
         AS INPUT_HASH
FROM EXAMEN_G9.DEV_I1.M1_FIT_INPUT
GROUP BY PROTOCOL_VARIANT;

-- All declared TEST candidates, including missing labels, for coverage and drift.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I1.M1_TEST_INPUT_IDENTITY AS
SELECT ph.PROTOCOL_VARIANT,
       TO_VARCHAR(COUNT(*)) || ':' ||
         TO_VARCHAR(HASH_AGG(f.ID, f.PERIOD, f.PREDICTION_MONTH, f.SAVINGS_LAG0,
                            l.TARGET_SAVINGS, f.SEGMENT)) AS INPUT_HASH
FROM EXAMEN_G9.DEV_I1.M1_FEATURES f
JOIN EXAMEN_G9.DEV_I1.M1_PHASES ph
  ON ph.PERIOD = TO_NUMBER(SPLIT_PART(f.PERIOD, '_', 2))
  AND f.PREDICTION_MONTH BETWEEN ph.MONTH_FROM AND ph.MONTH_TO AND ph.PHASE = 'TEST'
LEFT JOIN EXAMEN_G9.DEV_I1.M1_LABELS l
  ON l.PERIOD = f.PERIOD AND l.ID = f.ID AND l.TARGET_MONTH = f.PREDICTION_MONTH + 1
GROUP BY ph.PROTOCOL_VARIANT;

-- Raw quality facts per variant and phase. Candidates are every training-time pair
-- the phase declares; eligible are the ones that survive the availability gates. A
-- missing label therefore lowers coverage, it does not imply corruption.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I1.M1_QUALITY AS
SELECT
  e.PROTOCOL_VARIANT,
  e.PHASE,
  COUNT(*)                                                              AS ELIGIBLE_PAIRS,
  COUNT(DISTINCT e.ID || '|' || e.PERIOD || '|' || e.PREDICTION_MONTH)  AS DISTINCT_KEYS,
  COUNT(*) - COUNT(DISTINCT e.ID || '|' || e.PERIOD || '|' || e.PREDICTION_MONTH)
                                                                        AS DUPLICATE_KEYS,
  SUM(CASE WHEN e.X IS NULL THEN 1 ELSE 0 END)                          AS NULL_FEATURES,
  SUM(CASE WHEN e.Y IS NULL THEN 1 ELSE 0 END)                          AS NULL_LABELS,
  SUM(CASE WHEN e.X = 0 THEN 1 ELSE 0 END)                              AS ZERO_FEATURES,
  SUM(CASE WHEN e.X < 0 THEN 1 ELSE 0 END)                              AS NEGATIVE_FEATURES,
  SUM(CASE WHEN e.X::STRING IN ('NaN','Infinity','-Infinity') THEN 1 ELSE 0 END)
                                                                        AS NON_FINITE_FEATURES,
  SUM(CASE WHEN e.Y::STRING IN ('NaN','Infinity','-Infinity') THEN 1 ELSE 0 END)
                                                                        AS NON_FINITE_LABELS,
  COUNT(DISTINCT e.ID)                                                  AS ENTITIES
FROM EXAMEN_G9.DEV_I1.M1_EVALUATION e
GROUP BY e.PROTOCOL_VARIANT, e.PHASE
ORDER BY e.PROTOCOL_VARIANT, e.PHASE;
