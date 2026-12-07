-- I1 only. Read-only checks for the M1 scoring boundary.
-- Run after deploying 60_scoring_interface.sql and before any grant.

-- Expect exactly 6 columns, in this order.
SELECT COUNT(*) AS COLUMN_COUNT
FROM EXAMEN_G9.INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'DEV_I1' AND TABLE_NAME = 'V_M1_SCORING_INPUT';

SELECT ORDINAL_POSITION, COLUMN_NAME, DATA_TYPE
FROM EXAMEN_G9.INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'DEV_I1' AND TABLE_NAME = 'V_M1_SCORING_INPUT'
ORDER BY ORDINAL_POSITION;

-- Expect both views SECURE.
SELECT TABLE_NAME, IS_SECURE
FROM EXAMEN_G9.INFORMATION_SCHEMA.VIEWS
WHERE TABLE_SCHEMA = 'DEV_I1'
  AND TABLE_NAME IN ('V_M1_SCORING_INPUT', 'V_M1_FROZEN_COEFFICIENTS')
ORDER BY TABLE_NAME;

-- Expect rows only for cohorts 1-5 (months 1-11) and cohort 7 (month 11).
-- period_9 is unreachable by construction; this counts any leak as a violation.
SELECT COHORT_ID, COUNT(*) AS VISIBLE_ROWS, COUNT(DISTINCT ENTITY_KEY) AS ENTITIES,
       COUNT(*) - COUNT(DISTINCT ENTITY_KEY, RELATIVE_MONTH) AS DUPLICATE_KEYS,
       COUNT(*) - COUNT(SAVINGS_INDEX) AS NULL_VALUES,
       SUM(CASE WHEN SAVINGS_INDEX = 0 THEN 1 ELSE 0 END) AS OBSERVED_ZEROS
FROM EXAMEN_G9.DEV_I1.V_M1_SCORING_INPUT
GROUP BY COHORT_ID
ORDER BY COHORT_ID;

SELECT COUNT(*) AS OUT_OF_SCOPE_ROWS
FROM EXAMEN_G9.DEV_I1.V_M1_SCORING_INPUT
WHERE NOT COALESCE(
        (COHORT_ID BETWEEN 1 AND 5 AND RELATIVE_MONTH BETWEEN 1 AND 11)
     OR (COHORT_ID = 7 AND RELATIVE_MONTH = 11), FALSE);

-- Expect exactly one row: the artifact that was frozen, not any fit with the same hash.
SELECT CONFIG_HASH, MODEL_VERSION, CODE_VERSION, DATASET_HASH, PROTOCOL_VARIANT,
       SLOPE, INTERCEPT
FROM EXAMEN_G9.DEV_I1.V_M1_FROZEN_COEFFICIENTS;

-- Expect zero rows before enabling consumption: only the owning role holds a privilege.
-- After I2's authorization the expected result is exactly one more row for R_AUDITOR.
-- Exact grantee set per view, not just a row count. Two authorised consumers.
SHOW GRANTS ON VIEW EXAMEN_G9.DEV_I1.V_M1_SCORING_INPUT;
SELECT COUNT(*) AS GRANT_ROWS,
       COUNT_IF("grantee_name" NOT IN ('R_BI_ANALYST', 'R_AUDITOR', 'R_DEV_I2')) AS UNEXPECTED_GRANTS,
       LISTAGG("grantee_name" || ':' || "privilege", ', ')
         WITHIN GROUP (ORDER BY "grantee_name" || ':' || "privilege") AS GRANTS
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));
-- Expect UNEXPECTED_GRANTS = 0: the consumer role with the read privilege and the owner with ownership, R_DEV_I2:SELECT
SHOW GRANTS ON VIEW EXAMEN_G9.DEV_I1.V_M1_FROZEN_COEFFICIENTS;
SELECT COUNT(*) AS GRANT_ROWS,
       COUNT_IF("grantee_name" NOT IN ('R_BI_ANALYST', 'R_AUDITOR', 'R_DEV_I2')) AS UNEXPECTED_GRANTS,
       LISTAGG("grantee_name" || ':' || "privilege", ', ')
         WITHIN GROUP (ORDER BY "grantee_name" || ':' || "privilege") AS GRANTS
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));
-- Expect UNEXPECTED_GRANTS = 0: the consumer role with the read privilege and the owner with ownership, R_DEV_I2:SELECT
