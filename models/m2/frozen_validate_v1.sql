-- M2 frozen validation v1 (read-only). Cohort 7, window 9-11, anchor m=11.
-- Recomputes the training artifact in-query and compares the composite
-- segmentation against the sign-of-savings reference on the same rows.
WITH monthly_tr AS (
    SELECT ENTITY_KEY, COHORT_ID, RELATIVE_MONTH, SAVINGS_INDEX
    FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V1
    WHERE COHORT_ID BETWEEN 1 AND 5 AND RELATIVE_MONTH BETWEEN 9 AND 11
), hist_tr AS (
    SELECT ENTITY_KEY, COHORT_ID, RELATIVE_MONTH, SAVINGS_INDEX,
           LAG(RELATIVE_MONTH) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS pm,
           LAG(RELATIVE_MONTH, 2) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS fm,
           LAG(SAVINGS_INDEX) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS ps,
           LAG(SAVINGS_INDEX, 2) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS fs
    FROM monthly_tr
), feat_tr AS (
    SELECT SAVINGS_INDEX AS savings_level,
           SAVINGS_INDEX - ps AS savings_change,
           GREATEST(SAVINGS_INDEX, ps, fs) - LEAST(SAVINGS_INDEX, ps, fs) AS savings_range
    FROM hist_tr
    WHERE RELATIVE_MONTH = 11 AND pm = 10 AND fm = 9
      AND SAVINGS_INDEX IS NOT NULL AND ps IS NOT NULL AND fs IS NOT NULL
), stats AS (
    SELECT COUNT(*) AS train_n,
           AVG(savings_level) AS level_mean, AVG(savings_change) AS change_mean, AVG(savings_range) AS range_mean,
           COALESCE(1.0 / NULLIF(STDDEV_POP(savings_level), 0), 0) AS level_weight,
           COALESCE(1.0 / NULLIF(STDDEV_POP(savings_change), 0), 0) AS change_weight,
           COALESCE(1.0 / NULLIF(STDDEV_POP(savings_range), 0), 0) AS range_weight
    FROM feat_tr
), indexed AS (
    SELECT (savings_level - s.level_mean) * s.level_weight
         + (savings_change - s.change_mean) * s.change_weight
         - (savings_range - s.range_mean) * s.range_weight AS idx
    FROM feat_tr f CROSS JOIN stats s
), ranked AS (
    SELECT idx,
           COUNT(*) OVER (ORDER BY idx RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cum_n,
           COUNT(*) OVER () AS pop_n
    FROM indexed
), thr AS (
    SELECT MIN(CASE WHEN 3 * cum_n >= pop_n THEN idx END) AS lower_cut,
           MIN(CASE WHEN 3 * cum_n >= 2 * pop_n THEN idx END) AS upper_cut
    FROM ranked
), artifact AS (
    SELECT s.*, t.lower_cut, t.upper_cut
    FROM stats s CROSS JOIN thr t
    WHERE s.train_n >= 3 AND t.lower_cut < t.upper_cut
), monthly_va AS (
    SELECT ENTITY_KEY, COHORT_ID, RELATIVE_MONTH, SAVINGS_INDEX
    FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V1
    WHERE COHORT_ID = 7 AND RELATIVE_MONTH BETWEEN 9 AND 11
), hist_va AS (
    SELECT ENTITY_KEY, COHORT_ID, RELATIVE_MONTH, SAVINGS_INDEX,
           LAG(RELATIVE_MONTH) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS pm,
           LAG(RELATIVE_MONTH, 2) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS fm,
           LAG(SAVINGS_INDEX) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS ps,
           LAG(SAVINGS_INDEX, 2) OVER (PARTITION BY ENTITY_KEY, COHORT_ID ORDER BY RELATIVE_MONTH) AS fs
    FROM monthly_va
), feat_va AS (
    SELECT SAVINGS_INDEX AS savings_level,
           SAVINGS_INDEX - ps AS savings_change,
           GREATEST(SAVINGS_INDEX, ps, fs) - LEAST(SAVINGS_INDEX, ps, fs) AS savings_range,
           CASE WHEN SAVINGS_INDEX = 0 THEN 'ZERO_SAVINGS'
                WHEN SAVINGS_INDEX > 0 THEN 'POSITIVE_SAVINGS'
                ELSE 'NEGATIVE_SAVINGS' END AS reference_segment
    FROM hist_va
    WHERE RELATIVE_MONTH = 11 AND pm = 10 AND fm = 9
      AND SAVINGS_INDEX IS NOT NULL AND ps IS NOT NULL AND fs IS NOT NULL
), standardized AS (
    SELECT f.*, a.lower_cut, a.upper_cut,
           (f.savings_level - a.level_mean) * a.level_weight AS z_level,
           (f.savings_change - a.change_mean) * a.change_weight AS z_change,
           (f.savings_range - a.range_mean) * a.range_weight AS z_range
    FROM feat_va f CROSS JOIN artifact a
), assignments AS (
    SELECT 'COMPOSITE' AS method,
           CASE WHEN z_level + z_change - z_range <= lower_cut THEN 'INDEX_LOW'
                WHEN z_level + z_change - z_range <= upper_cut THEN 'INDEX_MID'
                ELSE 'INDEX_HIGH' END AS segment,
           savings_level, savings_change, savings_range, z_level, z_change, z_range
    FROM standardized
    UNION ALL
    SELECT 'SIGN_REFERENCE', reference_segment,
           savings_level, savings_change, savings_range, z_level, z_change, z_range
    FROM standardized
), profiles AS (
    SELECT method, segment, COUNT(*) AS segment_n,
           AVG(savings_level) AS mean_level, AVG(savings_change) AS mean_change, AVG(savings_range) AS mean_range,
           AVG(z_level) AS c_level, AVG(z_change) AS c_change, AVG(z_range) AS c_range
    FROM assignments
    GROUP BY method, segment
), overall AS (
    SELECT COUNT(*) AS eligible_n,
           AVG(z_level) AS c_level, AVG(z_change) AS c_change, AVG(z_range) AS c_range
    FROM standardized
), total AS (
    SELECT SUM(POWER(s.z_level - o.c_level, 2) + POWER(s.z_change - o.c_change, 2)
             + POWER(s.z_range - o.c_range, 2)) AS total_variation
    FROM standardized s CROSS JOIN overall o
)
SELECT p.method, p.segment, p.segment_n, o.eligible_n,
       ROUND(1.0 * p.segment_n / NULLIF(o.eligible_n, 0), 6) AS population_share,
       ROUND(p.mean_level, 6) AS mean_level, ROUND(p.mean_change, 6) AS mean_change,
       ROUND(p.mean_range, 6) AS mean_range,
       ROUND(SUM(p.segment_n * (POWER(p.c_level - o.c_level, 2)
             + POWER(p.c_change - o.c_change, 2) + POWER(p.c_range - o.c_range, 2)))
             OVER (PARTITION BY p.method) / NULLIF(t.total_variation, 0), 6) AS separation
FROM profiles p CROSS JOIN overall o CROSS JOIN total t
ORDER BY p.method, p.segment;
