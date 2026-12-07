-- M1 / scoring interface. Read-only boundary for the scoring consumer.
--
-- Deploy ONLY after I2 confirms the authorization and names the consumer role.
-- This file contains no GRANT: the owner deploys, I2 grants.
--
-- Why a view and not a grant on M1_FEATURES: a WHERE clause written by the
-- consumer is not an authorization boundary. The restriction has to live in
-- the object the consumer is allowed to read, so that the excluded cohorts are
-- unreachable by construction rather than by good behaviour.
--
-- Both views are SECURE: the consumer cannot read the definition nor reach the
-- underlying tables through them.

-- Features: only the columns needed to score, only the cohorts authorised by the
-- frozen ORDINAL_B grid. period_9 is the reserved TEST cohort and is absent from
-- the whitelist, so it cannot be selected even by mistake.
CREATE OR REPLACE SECURE VIEW EXAMEN_G9.DEV_I1.V_M1_SCORING_INPUT AS
WITH authorized AS (
    SELECT 1 AS COHORT_ID, 'period_1' AS SOURCE_COHORT, 1 AS MONTH_FROM, 11 AS MONTH_TO
    UNION ALL SELECT 2, 'period_2', 1, 11
    UNION ALL SELECT 3, 'period_3', 1, 11
    UNION ALL SELECT 4, 'period_4', 1, 11
    UNION ALL SELECT 5, 'period_5', 1, 11
    UNION ALL SELECT 7, 'period_7', 11, 11
), frozen_manifest AS (
    SELECT DATASET_VERSION
    FROM EXAMEN_G9.DEV_I1.M1_MANIFEST
    WHERE DATASET_VERSION = 'm1-liab-v1'
    GROUP BY DATASET_VERSION
    HAVING COUNT(*) = 1
       AND MIN(SHA256) = '81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1'
)
SELECT f.ID AS ENTITY_KEY,
       a.COHORT_ID,
       f.PREDICTION_MONTH AS RELATIVE_MONTH,
       f.SAVINGS_LAG0 AS SAVINGS_INDEX,
       f.SEGMENT,
       m.DATASET_VERSION
FROM EXAMEN_G9.DEV_I1.M1_FEATURES f
JOIN authorized a
  ON f.PERIOD = a.SOURCE_COHORT
 AND f.PREDICTION_MONTH BETWEEN a.MONTH_FROM AND a.MONTH_TO
CROSS JOIN frozen_manifest m;

-- Coefficients: the artifact that was actually frozen, not any fit that happens
-- to share a config hash. The freeze row fixes version, code and dataset; the fit
-- CALL evidence is what the freeze procedure itself required to accept a run, so
-- the join cannot silently pick a different run of the same configuration.
-- If the result is ambiguous the view returns zero rows instead of guessing.
CREATE OR REPLACE SECURE VIEW EXAMEN_G9.DEV_I1.V_M1_FROZEN_COEFFICIENTS AS
SELECT fz.CONFIG_HASH,
       fz.ARTIFACT_VERSION AS MODEL_VERSION,
       fz.CODE_VERSION,
       fz.DATASET_HASH,
       fz.PROTOCOL_VARIANT,
       r.SLOPE,
       r.INTERCEPT
FROM EXAMEN_G9.DEV_I1.M1_FREEZE fz
JOIN EXAMEN_G9.DEV_I1.M1_ARTIFACTS a
  ON a.CONFIG_HASH = fz.CONFIG_HASH
 AND a.MODEL_VERSION = fz.ARTIFACT_VERSION
 AND a.CODE_VERSION = fz.CODE_VERSION
 AND a.DATASET_HASH = fz.DATASET_HASH
JOIN EXAMEN_G9.DEV_I1.M1_RUNS r
  ON r.RUN_ID = a.RUN_ID
 AND r.CONFIG_HASH = a.CONFIG_HASH
 AND r.PROTOCOL_VARIANT = fz.PROTOCOL_VARIANT
WHERE EXISTS (
    SELECT 1 FROM EXAMEN_G9.DEV_I1.M1_CALL_EVIDENCE e
    WHERE e.RUN_ID = a.RUN_ID
      AND e.STAGE = 'fit'
      AND NULLIF(TRIM(e.CALL_QUERY_ID), '') IS NOT NULL
)
QUALIFY COUNT(*) OVER () = 1;
