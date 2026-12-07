-- Initial M2 release. No grants and no writes to the M1 source.
--
-- A release always wins over a same-name object. OR REPLACE is an atomic
-- drop+create, so a stale permissive definition left in the schema cannot
-- survive a re-release and silently serve rows outside the authorized scope.
-- COPY GRANTS keeps the consumer grant that I2 issues once, instead of
-- silently revoking I3's access on every re-release.
--
-- Dependency order matters: METADATA is replaced first and INPUT second, so a
-- consumer query issued during the release can fail but never sees a stale
-- scope. Both views are secure, so the definition is not exposed.
CREATE OR REPLACE SECURE VIEW EXAMEN_G9.DEV_I1.V_M2_SAVINGS_METADATA_V1 COPY GRANTS AS
WITH expected AS (
    SELECT 1 AS COHORT_ID, 'period_1' AS SOURCE_COHORT, 'BUILD' AS AUTHORIZED_PHASE,
           1 AS MONTH_FROM, 11 AS MONTH_TO, 84069 AS EXPECTED_COHORT_ENTITIES,
           944828 AS EXPECTED_SOURCE_ROWS, 861443 AS EXPECTED_VISIBLE_ROWS
    UNION ALL SELECT 2, 'period_2', 'BUILD', 1, 11, 85369, 958579, 873976
    UNION ALL SELECT 3, 'period_3', 'BUILD', 1, 11, 87007, 976760, 890562
    UNION ALL SELECT 4, 'period_4', 'BUILD', 1, 11, 88867, 998338, 910298
    UNION ALL SELECT 5, 'period_5', 'BUILD', 1, 11, 89375, 1003711, 915243
    UNION ALL SELECT 7, 'period_7', 'VALIDATION', 9, 11, 88113, 988250, 257193
), source_manifest AS (
    SELECT DATASET_VERSION
    FROM EXAMEN_G9.DEV_I1.M1_MANIFEST
    WHERE DATASET_VERSION = 'm1-liab-v1'
    GROUP BY DATASET_VERSION
    HAVING COUNT(*) = 1
      AND MIN(SHA256) = '81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1'
)
SELECT m.DATASET_VERSION, 'm2-savings-ordinal-v1' AS INPUT_CUT,
       e.COHORT_ID, e.SOURCE_COHORT, e.AUTHORIZED_PHASE, e.MONTH_FROM, e.MONTH_TO,
       e.EXPECTED_COHORT_ENTITIES, e.EXPECTED_SOURCE_ROWS, e.EXPECTED_VISIBLE_ROWS
FROM expected e CROSS JOIN source_manifest m;

CREATE OR REPLACE SECURE VIEW EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V1 COPY GRANTS AS
SELECT s.ID AS ENTITY_KEY, p.COHORT_ID, s.MONTH AS RELATIVE_MONTH, s.SAVINGS_INDEX
FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS s
JOIN EXAMEN_G9.DEV_I1.V_M2_SAVINGS_METADATA_V1 p
  ON s.PERIOD = p.SOURCE_COHORT AND s.MONTH BETWEEN p.MONTH_FROM AND p.MONTH_TO;
