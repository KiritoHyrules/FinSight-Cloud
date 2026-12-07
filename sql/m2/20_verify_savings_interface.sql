-- I1 only. Read-only checks. No reserved cohort and no entity-level result is
-- read back from this file; every count stays aggregate.
--
-- Deploy `10_savings_interface.sql` first, then run this file and compare each
-- result with the expectation stated above it. Do not enable consumption until
-- all six checks match.

-- Expect exactly 4 rows, in this order:
-- ENTITY_KEY, COHORT_ID, RELATIVE_MONTH, SAVINGS_INDEX.
SELECT COUNT(*) AS COLUMN_COUNT
FROM EXAMEN_G9.INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'DEV_I1' AND TABLE_NAME = 'V_M2_SAVINGS_INPUT_V1';

SELECT ORDINAL_POSITION, COLUMN_NAME, DATA_TYPE
FROM EXAMEN_G9.INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'DEV_I1' AND TABLE_NAME = 'V_M2_SAVINGS_INPUT_V1'
ORDER BY ORDINAL_POSITION;

-- Expect both rows present with IS_SECURE = TRUE.
SELECT TABLE_NAME, IS_SECURE
FROM EXAMEN_G9.INFORMATION_SCHEMA.VIEWS
WHERE TABLE_SCHEMA = 'DEV_I1'
  AND TABLE_NAME IN ('V_M2_SAVINGS_INPUT_V1', 'V_M2_SAVINGS_METADATA_V1')
ORDER BY TABLE_NAME;

-- Expect six rows, all with MATCHES_MANIFEST = TRUE and DUPLICATE_KEYS = 0.
WITH source_counts AS (
    SELECT p.COHORT_ID, COUNT(*) AS SOURCE_ROWS, COUNT(DISTINCT s.ID) AS SOURCE_ENTITIES
    FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_METADATA_V1 p
    JOIN EXAMEN_G9.DEV_I1.M1_STG_SAVINGS s ON s.PERIOD = p.SOURCE_COHORT
    GROUP BY p.COHORT_ID
), visible AS (
    SELECT COHORT_ID, COUNT(*) AS VISIBLE_ROWS, COUNT(DISTINCT ENTITY_KEY) AS VISIBLE_ENTITIES,
           COUNT(*) - COUNT(DISTINCT ENTITY_KEY, RELATIVE_MONTH) AS DUPLICATE_KEYS,
           COUNT(*) - COUNT(SAVINGS_INDEX) AS NULL_VALUES,
           SUM(CASE WHEN SAVINGS_INDEX = 0 THEN 1 ELSE 0 END) AS OBSERVED_ZEROS
    FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V1
    GROUP BY COHORT_ID
)
SELECT p.COHORT_ID, p.AUTHORIZED_PHASE, p.EXPECTED_COHORT_ENTITIES,
       p.EXPECTED_VISIBLE_ROWS, v.VISIBLE_ROWS, v.VISIBLE_ENTITIES,
       v.DUPLICATE_KEYS, v.NULL_VALUES, v.OBSERVED_ZEROS,
       COALESCE(s.SOURCE_ROWS = p.EXPECTED_SOURCE_ROWS
         AND s.SOURCE_ENTITIES = p.EXPECTED_COHORT_ENTITIES
         AND GET(m.MANIFEST:per_period_rows, p.SOURCE_COHORT)::NUMBER = s.SOURCE_ROWS
         AND v.VISIBLE_ROWS = p.EXPECTED_VISIBLE_ROWS, FALSE) AS MATCHES_MANIFEST
FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_METADATA_V1 p
JOIN EXAMEN_G9.DEV_I1.M1_MANIFEST m ON m.DATASET_VERSION = p.DATASET_VERSION
LEFT JOIN source_counts s ON s.COHORT_ID = p.COHORT_ID
LEFT JOIN visible v ON v.COHORT_ID = p.COHORT_ID
ORDER BY p.COHORT_ID;

-- Expect MATCHES_STAGING_CONTENT = TRUE.
-- A hash stored in the manifest proves what was registered, not what the mutable table
-- holds today. This compares the aggregates the manifest recorded at load time against
-- the current contents of M1_STG_SAVINGS, so a table altered after registration is
-- caught even though M1_MANIFEST still shows the same SHA256.
WITH staged AS (
    SELECT COUNT(*) AS STAGED_ROWS, COUNT(DISTINCT ID) AS STAGED_ENTITIES,
           COUNT(*) - COUNT(SAVINGS_INDEX) AS STAGED_NULLS,
           SUM(CASE WHEN SAVINGS_INDEX = 0 THEN 1 ELSE 0 END) AS STAGED_ZEROS,
           SUM(SAVINGS_INDEX) AS STAGED_TOTAL
    FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS
)
SELECT s.STAGED_ROWS, m.EXPECTED_ROWS,
       s.STAGED_ENTITIES, GET(m.MANIFEST, 'entities')::NUMBER AS MANIFEST_ENTITIES,
       s.STAGED_NULLS, GET(m.MANIFEST, 'null_savings')::NUMBER AS MANIFEST_NULLS,
       s.STAGED_ZEROS, GET(m.MANIFEST, 'zero_savings')::NUMBER AS MANIFEST_ZEROS,
       s.STAGED_TOTAL, GET(m.MANIFEST, 'sum_savings')::NUMBER(38,10) AS MANIFEST_TOTAL,
       (s.STAGED_ROWS = m.EXPECTED_ROWS
        AND s.STAGED_ENTITIES = GET(m.MANIFEST, 'entities')::NUMBER
        AND s.STAGED_NULLS = GET(m.MANIFEST, 'null_savings')::NUMBER
        AND s.STAGED_ZEROS = GET(m.MANIFEST, 'zero_savings')::NUMBER
        AND ABS(s.STAGED_TOTAL - GET(m.MANIFEST, 'sum_savings')::NUMBER(38,10)) < 0.0001
        AND GET(m.MANIFEST, 'ids_in_multiple_periods')::NUMBER = 0) AS MATCHES_STAGING_CONTENT
FROM staged s
CROSS JOIN EXAMEN_G9.DEV_I1.M1_MANIFEST m
WHERE m.DATASET_VERSION = 'm1-liab-v1';

-- Exact set per view: owner with ownership, each authorised consumer with the read
-- privilege, and no delegation. Any other pair, a missing pair, a duplicate or a
-- grant option turns this into a failure.
-- INPUT_V1 serves the two authorised consumers plus the owner.
SHOW GRANTS ON VIEW EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V1;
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

-- METADATA_V1 now also serves the experimental pipeline, authorised for the governed manifest.
SHOW GRANTS ON VIEW EXAMEN_G9.DEV_I1.V_M2_SAVINGS_METADATA_V1;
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

-- goes through COALESCE: `NOT (<predicate>)` alone would drop NULL keys.
SELECT COUNT(*) AS OUT_OF_SCOPE_ROWS
FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V1
WHERE NOT COALESCE(
        (COHORT_ID BETWEEN 1 AND 5 AND RELATIVE_MONTH BETWEEN 1 AND 11)
     OR (COHORT_ID = 7 AND RELATIVE_MONTH BETWEEN 9 AND 11), FALSE);
