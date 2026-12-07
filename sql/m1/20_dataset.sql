-- M1: build the model dataset with labels physically separated from features.
-- Features and labels live in different tables on purpose: scoring reads only
-- M1_FEATURES. The label is joined only inside fit/evaluation, and only for the
-- month the horizon actually observes.

USE ROLE R_BI_ANALYST;
USE WAREHOUSE WH_PC4;
USE DATABASE EXAMEN_G9;
USE SCHEMA DEV_I1;

ALTER SESSION SET QUERY_TAG = 'FINSIGHT_I1_M1_DATASET';

-- Cohorts are ordered by business step only. No calendar date is invented:
-- the source has no verifiable period-to-date mapping (see docs/informe/02).
CREATE OR REPLACE TABLE M1_PARTITIONS (
  PERIOD TEXT NOT NULL PRIMARY KEY,
  PHASE  TEXT NOT NULL,
  ORDINAL NUMBER(2,0) NOT NULL
);

INSERT INTO M1_PARTITIONS (PERIOD, PHASE, ORDINAL) VALUES
  ('period_1', 'TRAIN', 1),
  ('period_2', 'TRAIN', 2),
  ('period_3', 'TRAIN', 3),
  ('period_4', 'TRAIN', 4),
  ('period_5', 'TRAIN', 5),
  ('period_6', 'TRAIN', 6),
  ('period_7', 'VALIDATION', 7),
  ('period_8', 'VALIDATION', 8),
  ('period_9', 'TEST', 9);

-- Predictor side. Restricted to months 1..11 because a month-12 predictor has no
-- observable m+1 inside its own cohort, so it could never have a mature label.
-- SEGMENT is derived only from information available at the prediction instant.
CREATE OR REPLACE TABLE M1_FEATURES AS
SELECT
  ID,
  PERIOD,
  MONTH                              AS PREDICTION_MONTH,
  SAVINGS_INDEX                      AS SAVINGS_LAG0,
  CASE WHEN SAVINGS_INDEX = 0 THEN 'ZERO_SAVINGS' ELSE 'POSITIVE_SAVINGS' END AS SEGMENT
FROM M1_STG_SAVINGS
WHERE MONTH BETWEEN 1 AND 11
  AND SAVINGS_INDEX IS NOT NULL;

-- Label side. Never joined to scoring input.
CREATE OR REPLACE TABLE M1_LABELS AS
SELECT
  ID,
  PERIOD,
  MONTH           AS TARGET_MONTH,
  SAVINGS_INDEX   AS TARGET_SAVINGS
FROM M1_STG_SAVINGS
WHERE MONTH BETWEEN 2 AND 12
  AND SAVINGS_INDEX IS NOT NULL;

-- Single evaluation view. Only fit/evaluation may read it.
CREATE OR REPLACE VIEW M1_EVALUATION AS
SELECT
  f.ID,
  f.PERIOD,
  p.ORDINAL,
  p.PHASE,
  f.PREDICTION_MONTH,
  l.TARGET_MONTH,
  f.SAVINGS_LAG0 AS X,
  l.TARGET_SAVINGS AS Y,
  f.SEGMENT
FROM M1_FEATURES f
JOIN M1_LABELS l
  ON l.ID = f.ID AND l.PERIOD = f.PERIOD
 AND l.TARGET_MONTH = f.PREDICTION_MONTH + 1
JOIN M1_PARTITIONS p
  ON p.PERIOD = f.PERIOD;

-- Quality gate. Every count below must be read and recorded before fitting:
-- duplicate_keys must be 0, and non-finite / missing must be 0.
CREATE OR REPLACE VIEW M1_QUALITY AS
SELECT
  p.PHASE,
  COUNT(*)                                                   AS ELIGIBLE_PAIRS,
  COUNT(DISTINCT f.ID || '|' || f.PERIOD || '|' || f.PREDICTION_MONTH) AS DISTINCT_KEYS,
  COUNT(*) - COUNT(DISTINCT f.ID || '|' || f.PERIOD || '|' || f.PREDICTION_MONTH) AS DUPLICATE_KEYS,
  SUM(CASE WHEN f.SAVINGS_LAG0 IS NULL THEN 1 ELSE 0 END)    AS NULL_FEATURES,
  SUM(CASE WHEN e.Y IS NULL THEN 1 ELSE 0 END)               AS NULL_LABELS,
  SUM(CASE WHEN f.SAVINGS_LAG0 = 0 THEN 1 ELSE 0 END)        AS ZERO_FEATURES,
  SUM(CASE WHEN f.SAVINGS_LAG0 < 0 THEN 1 ELSE 0 END)        AS NEGATIVE_FEATURES,
  COUNT(DISTINCT f.ID)                                        AS ENTITIES
FROM M1_FEATURES f
JOIN M1_PARTITIONS p ON p.PERIOD = f.PERIOD
LEFT JOIN M1_EVALUATION e
  ON e.ID = f.ID AND e.PERIOD = f.PERIOD AND e.PREDICTION_MONTH = f.PREDICTION_MONTH
WHERE p.PHASE IN ('TRAIN', 'VALIDATION', 'TEST')
GROUP BY p.PHASE
ORDER BY p.PHASE;
