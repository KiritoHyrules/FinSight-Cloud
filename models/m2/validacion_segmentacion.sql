-- Entradas lógicas: una fase de validación autorizada y un solo artefacto candidato.
-- Usar la misma escala, grano y población al comparar el candidato y la referencia.
WITH transform AS (
    SELECT * FROM M2_CANDIDATE_TRANSFORM
    WHERE (SELECT COUNT(*) FROM M2_CANDIDATE_TRANSFORM) = 1
      AND lower_cut < upper_cut
), standardized AS (
    SELECT f.*, t.lower_cut, t.upper_cut,
           (f.savings_level - t.level_mean) * t.level_weight AS z_level,
           (f.savings_change - t.change_mean) * t.change_weight AS z_change,
           (f.savings_range - t.range_mean) * t.range_weight AS z_range
    FROM M2_VALIDATION_FEATURES f CROSS JOIN transform t
), assignments AS (
    SELECT *, 'COMPOSITE' AS method,
           CASE WHEN z_level + z_change - z_range <= lower_cut THEN 'INDEX_LOW'
                WHEN z_level + z_change - z_range <= upper_cut THEN 'INDEX_MID'
                ELSE 'INDEX_HIGH' END AS segment
    FROM standardized
    UNION ALL
    SELECT *, 'SIGN_REFERENCE', reference_segment FROM standardized
), profiles AS (
    SELECT method, segment, COUNT(*) AS segment_n,
           AVG(savings_level) AS mean_level, AVG(savings_change) AS mean_change,
           AVG(savings_range) AS mean_range,
           AVG(z_level) AS center_level, AVG(z_change) AS center_change,
           AVG(z_range) AS center_range
    FROM assignments
    GROUP BY method, segment
), overall AS (
    SELECT COUNT(*) AS eligible_n,
           AVG(z_level) AS center_level, AVG(z_change) AS center_change,
           AVG(z_range) AS center_range
    FROM standardized
), total AS (
    SELECT SUM(POWER(s.z_level - o.center_level, 2)
             + POWER(s.z_change - o.center_change, 2)
             + POWER(s.z_range - o.center_range, 2)) AS total_variation
    FROM standardized s CROSS JOIN overall o
)
SELECT p.method, p.segment, p.segment_n, o.eligible_n,
       1.0 * p.segment_n / NULLIF(o.eligible_n, 0) AS population_share,
       p.mean_level, p.mean_change, p.mean_range,
       p.center_level, p.center_change, p.center_range,
       SUM(p.segment_n * (POWER(p.center_level - o.center_level, 2)
                       + POWER(p.center_change - o.center_change, 2)
                       + POWER(p.center_range - o.center_range, 2)))
           OVER (PARTITION BY p.method) / NULLIF(t.total_variation, 0) AS separation
FROM profiles p CROSS JOIN overall o CROSS JOIN total t
ORDER BY p.method, p.segment;
