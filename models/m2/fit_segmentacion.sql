-- M2_TRAIN_FEATURES debe contener solo las ventanas autorizadas de entrenamiento.
-- La consulta devuelve el artefacto candidato; no escribe tablas ni abre TEST.
WITH training_stats AS (
    SELECT COUNT(*) AS train_n,
           AVG(savings_level) AS level_mean,
           AVG(savings_change) AS change_mean,
           AVG(savings_range) AS range_mean,
           COALESCE(1.0 / NULLIF(STDDEV_POP(savings_level), 0), 0) AS level_weight,
           COALESCE(1.0 / NULLIF(STDDEV_POP(savings_change), 0), 0) AS change_weight,
           COALESCE(1.0 / NULLIF(STDDEV_POP(savings_range), 0), 0) AS range_weight
    FROM M2_TRAIN_FEATURES
), indexed AS (
    SELECT (f.savings_level - s.level_mean) * s.level_weight
         + (f.savings_change - s.change_mean) * s.change_weight
         - (f.savings_range - s.range_mean) * s.range_weight AS savings_profile_index
    FROM M2_TRAIN_FEATURES f CROSS JOIN training_stats s
), ranked AS (
    SELECT savings_profile_index,
           COUNT(*) OVER (
               ORDER BY savings_profile_index RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
           ) AS cumulative_n,
           COUNT(*) OVER () AS population_n
    FROM indexed
), thresholds AS (
    SELECT MIN(CASE WHEN 3 * cumulative_n >= population_n THEN savings_profile_index END) AS lower_cut,
           MIN(CASE WHEN 3 * cumulative_n >= 2 * population_n THEN savings_profile_index END) AS upper_cut
    FROM ranked
)
SELECT s.*, t.lower_cut, t.upper_cut
FROM training_stats s CROSS JOIN thresholds t
WHERE s.train_n >= 3 AND t.lower_cut < t.upper_cut;
