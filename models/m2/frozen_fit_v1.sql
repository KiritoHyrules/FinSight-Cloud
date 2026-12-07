-- M2 frozen fit v1 (read-only). Anchor m=11, BUILD cohorts 1-5.
-- Reproduces the calibration artifact actually executed with R_AUDITOR on WH_PC4.
WITH monthly AS (
    SELECT ENTITY_KEY, COHORT_ID, RELATIVE_MONTH, SAVINGS_INDEX
    FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V1
    WHERE COHORT_ID BETWEEN 1 AND 5 AND RELATIVE_MONTH BETWEEN 9 AND 11
), hist AS (
    SELECT ENTITY_KEY, COHORT_ID, RELATIVE_MONTH, SAVINGS_INDEX,
           LAG(RELATIVE_MONTH) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS previous_month,
           LAG(RELATIVE_MONTH, 2) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS first_month,
           LAG(SAVINGS_INDEX) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS previous_savings,
           LAG(SAVINGS_INDEX, 2) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS first_savings
    FROM monthly
), feat AS (
    SELECT ENTITY_KEY, COHORT_ID,
           SAVINGS_INDEX AS savings_level,
           SAVINGS_INDEX - previous_savings AS savings_change,
           GREATEST(SAVINGS_INDEX, previous_savings, first_savings)
             - LEAST(SAVINGS_INDEX, previous_savings, first_savings) AS savings_range
    FROM hist
    WHERE RELATIVE_MONTH = 11
      AND previous_month = 10 AND first_month = 9
      AND SAVINGS_INDEX IS NOT NULL AND previous_savings IS NOT NULL AND first_savings IS NOT NULL
), stats AS (
    SELECT COUNT(*) AS train_n,
           AVG(savings_level) AS level_mean,
           AVG(savings_change) AS change_mean,
           AVG(savings_range) AS range_mean,
           COALESCE(1.0 / NULLIF(STDDEV_POP(savings_level), 0), 0) AS level_weight,
           COALESCE(1.0 / NULLIF(STDDEV_POP(savings_change), 0), 0) AS change_weight,
           COALESCE(1.0 / NULLIF(STDDEV_POP(savings_range), 0), 0) AS range_weight
    FROM feat
), indexed AS (
    SELECT (f.savings_level - s.level_mean) * s.level_weight
         + (f.savings_change - s.change_mean) * s.change_weight
         - (f.savings_range - s.range_mean) * s.range_weight AS idx
    FROM feat f CROSS JOIN stats s
), ranked AS (
    SELECT idx,
           COUNT(*) OVER (ORDER BY idx RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cum_n,
           COUNT(*) OVER () AS pop_n
    FROM indexed
), thr AS (
    SELECT MIN(CASE WHEN 3 * cum_n >= pop_n THEN idx END) AS lower_cut,
           MIN(CASE WHEN 3 * cum_n >= 2 * pop_n THEN idx END) AS upper_cut
    FROM ranked
)
SELECT 'FIT' AS STEP, s.train_n,
       TO_VARCHAR(s.level_mean) AS level_mean, TO_VARCHAR(s.change_mean) AS change_mean,
       TO_VARCHAR(s.range_mean) AS range_mean,
       TO_VARCHAR(s.level_weight) AS level_weight, TO_VARCHAR(s.change_weight) AS change_weight,
       TO_VARCHAR(s.range_weight) AS range_weight,
       TO_VARCHAR(t.lower_cut) AS lower_cut, TO_VARCHAR(t.upper_cut) AS upper_cut
FROM stats s CROSS JOIN thr t;

WITH monthly AS (
    SELECT ENTITY_KEY, COHORT_ID, RELATIVE_MONTH, SAVINGS_INDEX
    FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V1
    WHERE COHORT_ID BETWEEN 1 AND 5 AND RELATIVE_MONTH BETWEEN 9 AND 11
), hist AS (
    SELECT ENTITY_KEY, COHORT_ID, RELATIVE_MONTH, SAVINGS_INDEX,
           LAG(RELATIVE_MONTH) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS previous_month,
           LAG(RELATIVE_MONTH, 2) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS first_month,
           LAG(SAVINGS_INDEX) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS previous_savings,
           LAG(SAVINGS_INDEX, 2) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS first_savings
    FROM monthly
), feat AS (
    SELECT ENTITY_KEY, COHORT_ID
    FROM hist
    WHERE RELATIVE_MONTH = 11 AND previous_month = 10 AND first_month = 9
      AND SAVINGS_INDEX IS NOT NULL AND previous_savings IS NOT NULL AND first_savings IS NOT NULL
)
SELECT 'COVERAGE' AS STEP, f.COHORT_ID, COUNT(*) AS eligible_entities,
       m.EXPECTED_COHORT_ENTITIES
FROM feat f
JOIN EXAMEN_G9.DEV_I1.V_M2_SAVINGS_METADATA_V1 m ON m.COHORT_ID = f.COHORT_ID
GROUP BY f.COHORT_ID, m.EXPECTED_COHORT_ENTITIES
ORDER BY f.COHORT_ID;
