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

-- Two authorised consumers plus the owner.
SHOW GRANTS ON VIEW EXAMEN_G9.DEV_I1.V_M1_SCORING_INPUT;
WITH actual AS (
    SELECT "grantee_name" AS g, "privilege" AS p, "grant_option"::BOOLEAN AS d
    FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
), expected AS (
    SELECT column1 AS g, column2 AS p, column3::BOOLEAN AS d
    FROM VALUES ('R_BI_ANALYST','OWNERSHIP',FALSE), ('R_AUDITOR','SELECT',FALSE), ('R_DEV_I2','SELECT',FALSE)
), unexpected AS (
    SELECT g, p FROM actual EXCEPT SELECT g, p FROM expected
), missing AS (
    SELECT g, p FROM expected EXCEPT SELECT g, p FROM actual
), duplicated AS (
    SELECT g, p FROM actual GROUP BY g, p HAVING COUNT(*) > 1
)
SELECT (SELECT COUNT(*) FROM unexpected)  AS UNEXPECTED_PAIRS,
       (SELECT COUNT(*) FROM missing)     AS MISSING_PAIRS,
       (SELECT COUNT(*) FROM duplicated)  AS DUPLICATE_PAIRS,
       (SELECT COUNT(*) FROM actual WHERE d) AS DELEGATIONS,
       (SELECT LISTAGG(g || ':' || p, ', ') WITHIN GROUP (ORDER BY g || ':' || p)
          FROM actual) AS ACTUAL_PAIRS;
-- Expect all four counters at 0 and ACTUAL_PAIRS equal to the expected set.

-- Two authorised consumers plus the owner.
SHOW GRANTS ON VIEW EXAMEN_G9.DEV_I1.V_M1_FROZEN_COEFFICIENTS;
WITH actual AS (
    SELECT "grantee_name" AS g, "privilege" AS p, "grant_option"::BOOLEAN AS d
    FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
), expected AS (
    SELECT column1 AS g, column2 AS p, column3::BOOLEAN AS d
    FROM VALUES ('R_BI_ANALYST','OWNERSHIP',FALSE), ('R_AUDITOR','SELECT',FALSE), ('R_DEV_I2','SELECT',FALSE)
), unexpected AS (
    SELECT g, p FROM actual EXCEPT SELECT g, p FROM expected
), missing AS (
    SELECT g, p FROM expected EXCEPT SELECT g, p FROM actual
), duplicated AS (
    SELECT g, p FROM actual GROUP BY g, p HAVING COUNT(*) > 1
)
SELECT (SELECT COUNT(*) FROM unexpected)  AS UNEXPECTED_PAIRS,
       (SELECT COUNT(*) FROM missing)     AS MISSING_PAIRS,
       (SELECT COUNT(*) FROM duplicated)  AS DUPLICATE_PAIRS,
       (SELECT COUNT(*) FROM actual WHERE d) AS DELEGATIONS,
       (SELECT LISTAGG(g || ':' || p, ', ') WITHIN GROUP (ORDER BY g || ':' || p)
          FROM actual) AS ACTUAL_PAIRS;
-- Expect all four counters at 0 and ACTUAL_PAIRS equal to the expected set.
