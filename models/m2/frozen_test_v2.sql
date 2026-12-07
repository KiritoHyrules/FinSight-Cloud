-- Render with frozen_config.py --reserved-sql before running once in Snowflake.
-- Read only the two reserved V2 views. Return aggregate profiles and gate checks.
WITH manifest AS (
    SELECT COUNT(*) AS manifest_rows,
           MAX(EXPECTED_COHORT_ENTITIES) AS expected_n,
           MAX(EXPECTED_VISIBLE_ROWS) AS expected_rows
    FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_METADATA_V2
    WHERE DATASET_VERSION = 'm1-liab-v1' AND INPUT_CUT = 'm2-savings-ordinal-v2'
      AND AUTHORIZED_PHASE = 'RESERVED_FINAL_EVALUATION'
      AND COHORT_ID = 9 AND MONTH_FROM = 9 AND MONTH_TO = 11
), input_groups AS (
    SELECT ENTITY_KEY,
           COUNT(*) AS source_rows, COUNT(DISTINCT RELATIVE_MONTH) AS months_observed,
           COUNT(SAVINGS_INDEX) AS valid_values,
           COUNT_IF(NOT COALESCE(COHORT_ID = 9 AND RELATIVE_MONTH IN (9, 10, 11), FALSE))
               AS scope_errors,
           MAX(IFF(RELATIVE_MONTH = 11, SAVINGS_INDEX, NULL)) AS level_at_anchor,
           MAX(IFF(RELATIVE_MONTH = 10, SAVINGS_INDEX, NULL)) AS prior_level,
           MAX(SAVINGS_INDEX) - MIN(SAVINGS_INDEX) AS savings_range
    FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V2
    GROUP BY ENTITY_KEY
), audit AS (
    SELECT COUNT(ENTITY_KEY) AS input_entities, SUM(source_rows) AS input_rows,
           SUM(COALESCE(scope_errors, 0)) AS out_of_scope_rows,
           SUM(source_rows - months_observed) AS extra_rows,
           COALESCE(COUNT_IF(ENTITY_KEY IS NULL), 0) AS null_key_groups,
           COALESCE(COUNT_IF(ENTITY_KEY IS NOT NULL
                             AND (months_observed < 3 OR valid_values < 3)), 0) AS incomplete_windows
    FROM input_groups
), features AS (
    SELECT level_at_anchor AS level, level_at_anchor - prior_level AS change, savings_range
    FROM input_groups
    WHERE ENTITY_KEY IS NOT NULL AND source_rows = 3 AND months_observed = 3
      AND valid_values = 3 AND COALESCE(scope_errors, 0) = 0
), scaled AS (
    SELECT *,
           (level - $level_mean) * $level_weight AS z_level,
           (change - $change_mean) * $change_weight AS z_change,
           (savings_range - $range_mean) * $range_weight AS z_range
    FROM features
), assignments AS (
    SELECT 'COMPOSITE' AS method,
           CASE WHEN z_level + z_change - z_range <= $lower THEN 'INDEX_LOW'
                WHEN z_level + z_change - z_range <= $upper THEN 'INDEX_MID'
                ELSE 'INDEX_HIGH' END AS segment,
           level, change, savings_range, z_level, z_change, z_range
    FROM scaled
    UNION ALL
    SELECT 'SIGN_REFERENCE',
           CASE WHEN level = 0 THEN 'ZERO_SAVINGS'
                WHEN level > 0 THEN 'POSITIVE_SAVINGS' ELSE 'NEGATIVE_SAVINGS' END,
           level, change, savings_range, z_level, z_change, z_range
    FROM scaled
), catalog AS (
    SELECT column1 AS method, column2 AS segment FROM VALUES
        ('COMPOSITE', 'INDEX_LOW'), ('COMPOSITE', 'INDEX_MID'), ('COMPOSITE', 'INDEX_HIGH'),
        ('SIGN_REFERENCE', 'NEGATIVE_SAVINGS'), ('SIGN_REFERENCE', 'POSITIVE_SAVINGS'),
        ('SIGN_REFERENCE', 'ZERO_SAVINGS')
), profiles AS (
    SELECT c.method, c.segment, COUNT(a.segment) AS segment_n,
           AVG(a.level) AS mean_level, AVG(a.change) AS mean_change,
           AVG(a.savings_range) AS mean_range,
           AVG(a.z_level) AS z_level, AVG(a.z_change) AS z_change, AVG(a.z_range) AS z_range
    FROM catalog c LEFT JOIN assignments a USING (method, segment)
    GROUP BY c.method, c.segment
), overall AS (
    SELECT COUNT(*) AS eligible_n,
           AVG(z_level) AS z_level, AVG(z_change) AS z_change, AVG(z_range) AS z_range
    FROM scaled
), total AS (
    SELECT SUM(POWER(s.z_level - o.z_level, 2) + POWER(s.z_change - o.z_change, 2)
               + POWER(s.z_range - o.z_range, 2)) AS variation
    FROM scaled s CROSS JOIN overall o
), scored AS (
    SELECT p.*, o.eligible_n,
           p.segment_n::NUMBER(38, 12) / NULLIF(o.eligible_n, 0) AS share,
           SUM(COALESCE(p.segment_n * (
               POWER(p.z_level - o.z_level, 2) + POWER(p.z_change - o.z_change, 2)
               + POWER(p.z_range - o.z_range, 2)), 0))
             OVER (PARTITION BY p.method) / NULLIF(t.variation, 0) AS separation
    FROM profiles p CROSS JOIN overall o CROSS JOIN total t
), comparison AS (
    SELECT MAX(IFF(method = 'COMPOSITE', separation, NULL)) AS candidate_separation,
           MAX(IFF(method = 'SIGN_REFERENCE', separation, NULL)) AS reference_separation,
           MIN(IFF(method = 'COMPOSITE', segment_n, NULL)) AS smallest_segment
    FROM scored
)
SELECT s.method, s.segment, s.segment_n, s.eligible_n, m.expected_n,
       ROUND(100.0 * s.eligible_n / NULLIF(m.expected_n, 0), 6) AS coverage_pct,
       ROUND(s.share, 6) AS population_share, ROUND(s.separation, 6) AS separation,
       ROUND(s.mean_level, 6) AS mean_level, ROUND(s.mean_change, 6) AS mean_change,
       ROUND(s.mean_range, 6) AS mean_range, a.input_entities, a.input_rows,
       a.incomplete_windows, a.extra_rows, a.out_of_scope_rows, a.null_key_groups,
       CASE
           WHEN NOT COALESCE(m.manifest_rows = 1 AND a.input_entities = m.expected_n
                AND a.input_rows = m.expected_rows AND a.extra_rows = 0
                AND a.out_of_scope_rows = 0 AND a.null_key_groups = 0
                AND s.eligible_n BETWEEN 1 AND m.expected_n
                AND s.eligible_n + a.incomplete_windows = m.expected_n
                AND c.candidate_separation IS NOT NULL
                AND c.reference_separation IS NOT NULL, FALSE) THEN 'BLOCKED'
           WHEN c.candidate_separation > c.reference_separation
                AND 20 * c.smallest_segment >= s.eligible_n THEN 'PASS'
           ELSE 'FAIL'
       END AS frozen_criterion,
       '$config_hash' AS config_hash,
       SYSDATE() AS evaluated_at_utc
FROM scored s CROSS JOIN manifest m CROSS JOIN audit a CROSS JOIN comparison c
ORDER BY s.method, s.segment;
