-- M2 / reserved-cohort interface, version 2.
--
-- Independent of V1 on purpose: V1 keeps serving BUILD (cohorts 1-5) and
-- VALIDATION (cohort 7) exactly as it does today. This file neither replaces nor
-- widens it, and a consumer of V1 sees no change.
--
-- Deploy ONLY after both of these exist, in this order:
--   1. I3's freeze of the M2 artifact and protocol: config_hash, artifact identity,
--      parameters, reference and evaluation criterion fixed before TEST.
--   2. I2's explicit authorization for THIS deployment and its compute (S/0).
-- I3's evaluation authorization does not authorize our deployment.
--
-- Scope: period_9, months 9-11 only. Month 12 is out by construction. No labels,
-- no staging table, no M1 reserved results.

CREATE OR REPLACE SECURE VIEW EXAMEN_G9.DEV_I1.V_M2_SAVINGS_METADATA_V2 AS
WITH expected AS (
    SELECT 9 AS COHORT_ID, 'period_9' AS SOURCE_COHORT, 'RESERVED_FINAL_EVALUATION' AS AUTHORIZED_PHASE,
           9 AS MONTH_FROM, 11 AS MONTH_TO, 89361 AS EXPECTED_COHORT_ENTITIES,
           1016010 AS EXPECTED_SOURCE_ROWS, 263939 AS EXPECTED_VISIBLE_ROWS
), source_manifest AS (
    SELECT DATASET_VERSION
    FROM EXAMEN_G9.DEV_I1.M1_MANIFEST
    WHERE DATASET_VERSION = 'm1-liab-v1'
    GROUP BY DATASET_VERSION
    HAVING COUNT(*) = 1
       AND MIN(SHA256) = '81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1'
)
SELECT m.DATASET_VERSION, 'm2-savings-ordinal-v2' AS INPUT_CUT,
       e.COHORT_ID, e.SOURCE_COHORT, e.AUTHORIZED_PHASE, e.MONTH_FROM, e.MONTH_TO,
       e.EXPECTED_COHORT_ENTITIES, e.EXPECTED_SOURCE_ROWS, e.EXPECTED_VISIBLE_ROWS
FROM expected e CROSS JOIN source_manifest m;

CREATE OR REPLACE SECURE VIEW EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V2 AS
SELECT s.ID AS ENTITY_KEY, p.COHORT_ID, s.MONTH AS RELATIVE_MONTH, s.SAVINGS_INDEX
FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS s
JOIN EXAMEN_G9.DEV_I1.V_M2_SAVINGS_METADATA_V2 p
  ON s.PERIOD = p.SOURCE_COHORT
 AND s.MONTH BETWEEN p.MONTH_FROM AND p.MONTH_TO;
