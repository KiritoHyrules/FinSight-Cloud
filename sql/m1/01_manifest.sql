-- M1 / register the measured manifest and the two phase grids.
--
-- These numbers are not estimates: they were measured on the full source and are
-- reproduced by the local manifest. Putting them in a table is what lets the quality
-- gate reconcile the cloud load instead of trusting it.

USE ROLE R_BI_ANALYST;
USE WAREHOUSE WH_PC4;
USE DATABASE EXAMEN_G9;
USE SCHEMA DEV_I1;

ALTER SESSION SET QUERY_TAG = 'FINSIGHT_I1_M1_MANIFEST';

MERGE INTO EXAMEN_G9.DEV_I1.M1_MANIFEST t
USING (
  SELECT
    'm1-liab-v1'::TEXT AS DATASET_VERSION,
    '81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1'::TEXT AS SHA256,
    786720448::NUMBER AS SOURCE_BYTES,
    78768778::NUMBER  AS GZ_BYTES,
    8876560::NUMBER   AS EXPECTED_ROWS,
    790580::NUMBER    AS EXPECTED_ENTITIES,
    PARSE_JSON('{
      "license": "ODbL 1.0",
      "source": "liabilities.csv, KaggleHub jcrb22/data-banco-bbva v1",
      "columns": ["period", "month", "id", "savings_index"],
      "source_bytes": 786720448,
      "gz_bytes": 78768778,
      "sha256": "81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1",
      "rows": 8876560,
      "distinct_keys": 8876560,
      "entities": 790580,
      "customers_total": 809579,
      "customers_without_savings": 18999,
      "null_savings": 0,
      "zero_savings": 286679,
      "negative_savings": 0,
      "month12_rows": 781206,
      "sum_savings": 27878375.5445,
      "per_period_rows": {
        "period_1": 944828, "period_2": 958579, "period_3": 976760,
        "period_4": 998338, "period_5": 1003711, "period_6": 999663,
        "period_7": 988250, "period_8": 990421, "period_9": 1016010
      },
      "ids_in_multiple_periods": 0,
      "months_valid": true,
      "protocol_a": {"train_pairs": 5351169, "validation_pairs": 1799343, "test_pairs": 923985},
      "protocol_b": {"train_pairs": 4441784, "validation_pairs": 86194, "test_pairs": 88047}
    }') AS MANIFEST
) s
ON t.DATASET_VERSION = s.DATASET_VERSION
WHEN MATCHED AND (t.SHA256 <> s.SHA256 OR t.MANIFEST <> s.MANIFEST) THEN UPDATE SET
  t.SHA256 = s.SHA256, t.SOURCE_BYTES = s.SOURCE_BYTES, t.GZ_BYTES = s.GZ_BYTES,
  t.EXPECTED_ROWS = s.EXPECTED_ROWS, t.EXPECTED_ENTITIES = s.EXPECTED_ENTITIES,
  t.MANIFEST = s.MANIFEST, t.REGISTERED_AT = SYSDATE()
WHEN NOT MATCHED THEN INSERT
  (DATASET_VERSION, SHA256, SOURCE_BYTES, GZ_BYTES, EXPECTED_ROWS, EXPECTED_ENTITIES, MANIFEST)
  VALUES (s.DATASET_VERSION, s.SHA256, s.SOURCE_BYTES, s.GZ_BYTES,
          s.EXPECTED_ROWS, s.EXPECTED_ENTITIES, s.MANIFEST);

-- Phase grid. Cohort order is documented; the month grid is the practitioner's choice
-- and is recorded per variant so the choice is auditable.
MERGE INTO EXAMEN_G9.DEV_I1.M1_PHASES t
USING (
  SELECT column1::TEXT AS PROTOCOL_VARIANT, column2::NUMBER AS PERIOD,
         column3::TEXT AS PHASE, column4::NUMBER AS MONTH_FROM, column5::NUMBER AS MONTH_TO
  FROM VALUES
    -- ORDINAL_A: wide sample, weak forward separation
    ('ORDINAL_A', 1, 'TRAIN', 1, 11), ('ORDINAL_A', 2, 'TRAIN', 1, 11),
    ('ORDINAL_A', 3, 'TRAIN', 1, 11), ('ORDINAL_A', 4, 'TRAIN', 1, 11),
    ('ORDINAL_A', 5, 'TRAIN', 1, 11), ('ORDINAL_A', 6, 'TRAIN', 1, 11),
    ('ORDINAL_A', 7, 'VALIDATION', 1, 11), ('ORDINAL_A', 8, 'VALIDATION', 1, 11),
    ('ORDINAL_A', 9, 'TEST', 1, 11),
    -- ORDINAL_B: separated cohorts, one forward instant each
    ('ORDINAL_B', 1, 'TRAIN', 1, 11), ('ORDINAL_B', 2, 'TRAIN', 1, 11),
    ('ORDINAL_B', 3, 'TRAIN', 1, 11), ('ORDINAL_B', 4, 'TRAIN', 1, 11),
    ('ORDINAL_B', 5, 'TRAIN', 1, 11),
    ('ORDINAL_B', 7, 'VALIDATION', 11, 11),
    ('ORDINAL_B', 9, 'TEST', 11, 11)
) s
ON  t.PROTOCOL_VARIANT = s.PROTOCOL_VARIANT AND t.PERIOD = s.PERIOD
WHEN MATCHED THEN UPDATE SET
  t.PHASE = s.PHASE, t.MONTH_FROM = s.MONTH_FROM, t.MONTH_TO = s.MONTH_TO
WHEN NOT MATCHED THEN INSERT (PROTOCOL_VARIANT, PERIOD, PHASE, MONTH_FROM, MONTH_TO)
  VALUES (s.PROTOCOL_VARIANT, s.PERIOD, s.PHASE, s.MONTH_FROM, s.MONTH_TO);

-- Rows in M1_PHASES must match the protocol definition exactly; a stale row from an
-- edited protocol would silently change what "VALIDATION" means.
SELECT PROTOCOL_VARIANT, PHASE, LISTAGG(PERIOD, ',') WITHIN GROUP (ORDER BY PERIOD) AS PERIODS,
       MIN(MONTH_FROM) AS MONTH_FROM, MAX(MONTH_TO) AS MONTH_TO
FROM EXAMEN_G9.DEV_I1.M1_PHASES
GROUP BY PROTOCOL_VARIANT, PHASE
ORDER BY PROTOCOL_VARIANT, PHASE;
