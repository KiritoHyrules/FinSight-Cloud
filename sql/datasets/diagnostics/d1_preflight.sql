-- Read-only. Bind the five adapters before use; see README.md.
WITH predictions AS (
    SELECT p.*,
        COUNT(*) OVER (PARTITION BY prediction_id) AS id_rows,
        COUNT(*) OVER (PARTITION BY entity_key, prediction_at, target_period, horizon) AS key_rows
    FROM D1_INPUT_PREDICTIONS p
), clean_predictions AS (
    SELECT * FROM predictions
    WHERE id_rows = 1 AND key_rows = 1 AND prediction_id IS NOT NULL
      AND entity_key IS NOT NULL AND prediction_at IS NOT NULL
      AND target_period IS NOT NULL AND horizon IS NOT NULL
), ambiguity AS (
    SELECT COUNT(*) AS bad_rows FROM predictions
    WHERE id_rows <> 1 OR key_rows <> 1 OR prediction_id IS NULL OR entity_key IS NULL
       OR prediction_at IS NULL OR target_period IS NULL OR horizon IS NULL
), phases AS (
    SELECT 'TRAIN' AS phase, 1 AS phase_order UNION ALL
    SELECT 'VALIDATION', 2 UNION ALL SELECT 'TEST', 3
), window_plan AS (
    SELECT CASE WHEN
        (SELECT COUNT(*) FROM D1_INPUT_WINDOWS) = 3
        AND (SELECT COUNT(DISTINCT w.phase) FROM D1_INPUT_WINDOWS w JOIN phases p ON p.phase = w.phase
             WHERE w.starts_at < w.ends_before AND w.label_as_of >= w.starts_at) = 3
        AND NOT EXISTS (
            SELECT 1 FROM D1_INPUT_WINDOWS a JOIN phases pa ON pa.phase = a.phase
            JOIN D1_INPUT_WINDOWS b ON 1 = 1 JOIN phases pb ON pb.phase = b.phase
            WHERE pa.phase_order < pb.phase_order
              AND (a.ends_before > b.starts_at OR a.label_as_of > b.starts_at)
        ) THEN 1 ELSE 0 END AS valid_plan
), assignments AS (
    SELECT p.*, w.phase, w.label_as_of
    FROM clean_predictions p CROSS JOIN window_plan plan
    JOIN D1_INPUT_WINDOWS w ON p.prediction_at >= w.starts_at AND p.prediction_at < w.ends_before
    WHERE plan.valid_plan = 1
), requirements AS (
    SELECT prediction_id, source_key, feature_period, COUNT(*) AS requirement_rows
    FROM D1_INPUT_REQUIREMENTS GROUP BY prediction_id, source_key, feature_period
), feature_matches AS (
    SELECT p.prediction_id, r.source_key, r.feature_period, r.requirement_rows,
        f.feature_value, f.available_at, f.cut_access_at,
        CASE WHEN f.entity_key IS NOT NULL THEN 1 ELSE 0 END AS has_source_row,
        CASE WHEN f.available_at <= p.prediction_at AND f.cut_access_at <= p.prediction_at
             THEN 1 ELSE 0 END AS timely,
        CASE WHEN f.available_at IS NOT NULL AND f.cut_access_at IS NOT NULL
               AND (f.available_at > p.prediction_at OR f.cut_access_at > p.prediction_at)
             THEN 1 ELSE 0 END AS later,
        CASE WHEN f.available_at >= f.cut_access_at THEN f.available_at ELSE f.cut_access_at END AS known_at
    FROM clean_predictions p JOIN requirements r ON r.prediction_id = p.prediction_id
    LEFT JOIN D1_INPUT_FEATURES f ON f.entity_key = p.entity_key AND f.source_key = r.source_key
        AND f.feature_period = r.feature_period
), ranked_features AS (
    SELECT *, DENSE_RANK() OVER (
        PARTITION BY prediction_id, source_key, feature_period ORDER BY timely DESC, known_at DESC
    ) AS version_rank
    FROM feature_matches
), feature_slots AS (
    SELECT prediction_id, source_key, feature_period, MAX(requirement_rows) AS requirement_rows,
        SUM(has_source_row) AS matched_rows, SUM(later) AS later_rows,
        SUM(CASE WHEN timely = 1 AND version_rank = 1 THEN 1 ELSE 0 END) AS top_rows,
        MAX(CASE WHEN timely = 1 AND version_rank = 1 THEN feature_value END) AS observed_value
    FROM ranked_features GROUP BY prediction_id, source_key, feature_period
), feature_status AS (
    SELECT *, CASE
        WHEN requirement_rows <> 1 OR source_key IS NULL OR feature_period IS NULL THEN 'FEATURE_BAD_REQUIREMENT'
        WHEN matched_rows = 0 THEN 'FEATURE_NO_SOURCE_ROW'
        WHEN top_rows = 0 THEN 'FEATURE_NO_ELIGIBLE_VERSION'
        WHEN top_rows > 1 THEN 'FEATURE_TIE'
        WHEN observed_value IS NULL THEN 'FEATURE_EXPLICIT_NULL'
        WHEN observed_value = 0 THEN 'FEATURE_ZERO'
        WHEN observed_value < 0 THEN 'FEATURE_NEGATIVE'
        ELSE 'FEATURE_POSITIVE' END AS metric
    FROM feature_slots
), feature_ready AS (
    SELECT prediction_id, SUM(CASE WHEN metric IN ('FEATURE_ZERO', 'FEATURE_NEGATIVE', 'FEATURE_POSITIVE')
                                  THEN 0 ELSE 1 END) AS unresolved
    FROM feature_status GROUP BY prediction_id
), label_grain AS (
    SELECT entity_key, target_period, horizon, COUNT(*) AS version_rows
    FROM D1_INPUT_LABELS GROUP BY entity_key, target_period, horizon
), label_entity AS (
    SELECT entity_key, SUM(version_rows) AS version_rows FROM label_grain GROUP BY entity_key
), ranked_labels AS (
    SELECT a.prediction_id, l.mature_at, l.label_value,
        DENSE_RANK() OVER (PARTITION BY a.prediction_id ORDER BY
            CASE WHEN l.available_at >= l.cut_access_at THEN l.available_at ELSE l.cut_access_at END DESC
        ) AS version_rank
    FROM assignments a JOIN D1_INPUT_LABELS l
      ON l.entity_key = a.entity_key AND l.target_period = a.target_period AND l.horizon = a.horizon
     AND l.available_at <= a.label_as_of AND l.cut_access_at <= a.label_as_of
), label_latest AS (
    SELECT prediction_id, COUNT(*) AS top_rows,
        MAX(mature_at) AS mature_at, MAX(label_value) AS observed_value
    FROM ranked_labels WHERE version_rank = 1 GROUP BY prediction_id
), scored AS (
    SELECT a.*, f.unresolved, CASE
        WHEN a.prediction_at >= a.label_as_of OR l.top_rows IS NULL THEN 'LABEL_NOT_AVAILABLE'
        WHEN l.top_rows <> 1 THEN 'LABEL_TIE'
        WHEN l.mature_at IS NULL OR l.mature_at < a.prediction_at THEN 'LABEL_MATURITY_UNVERIFIED'
        WHEN l.mature_at > a.label_as_of THEN 'IMMATURE_LABEL'
        WHEN l.observed_value IS NULL THEN 'LABEL_EXPLICIT_NULL'
        ELSE 'READY_LABEL' END AS label_status
    FROM assignments a LEFT JOIN feature_ready f ON f.prediction_id = a.prediction_id
    LEFT JOIN label_latest l ON l.prediction_id = a.prediction_id
), window_metrics AS (
    SELECT p.phase, COUNT(s.prediction_id) AS candidate_rows,
        SUM(CASE WHEN s.label_status = 'READY_LABEL' AND s.unresolved = 0
                  AND a.bad_rows = 0 THEN 1 ELSE 0 END) AS eligible,
        SUM(CASE WHEN s.prediction_id IS NOT NULL AND (s.unresolved IS NULL OR s.unresolved > 0)
                  THEN 1 ELSE 0 END) AS unresolved_features
    FROM phases p CROSS JOIN ambiguity a LEFT JOIN scored s ON s.phase = p.phase GROUP BY p.phase
)
SELECT 'PREFLIGHT' AS section, '' AS dimension_1, '' AS dimension_2, 'VALID_WINDOW_PLAN' AS metric,
       valid_plan AS observed_count FROM window_plan
UNION ALL SELECT 'PREFLIGHT', '', '', 'AMBIGUOUS_PREDICTION_ROWS', bad_rows FROM ambiguity
UNION ALL SELECT 'PREFLIGHT', '', '', 'PREDICTIONS_OUTSIDE_WINDOWS',
    COUNT(*) FROM clean_predictions p LEFT JOIN assignments a ON a.prediction_id = p.prediction_id
    WHERE a.prediction_id IS NULL
UNION ALL SELECT 'SOURCE', source_key, CAST(feature_period AS VARCHAR), 'OBSERVED_ROWS', COUNT(*)
    FROM D1_INPUT_FEATURES GROUP BY source_key, feature_period
UNION ALL SELECT 'SOURCE', source_key, CAST(feature_period AS VARCHAR), 'UNKNOWN_AVAILABILITY_ROWS',
    SUM(CASE WHEN available_at IS NULL OR cut_access_at IS NULL THEN 1 ELSE 0 END)
    FROM D1_INPUT_FEATURES GROUP BY source_key, feature_period
UNION ALL SELECT 'SOURCE_AVAILABLE_AT', source_key, CAST(feature_period AS VARCHAR),
    CAST(CASE WHEN available_at >= cut_access_at THEN available_at ELSE cut_access_at END AS VARCHAR), COUNT(*)
    FROM D1_INPUT_FEATURES WHERE available_at IS NOT NULL AND cut_access_at IS NOT NULL
    GROUP BY source_key, feature_period, CASE WHEN available_at >= cut_access_at THEN available_at ELSE cut_access_at END
UNION ALL SELECT 'PREDICTION', CAST(prediction_at AS VARCHAR), horizon, 'CANDIDATES', COUNT(*)
    FROM clean_predictions GROUP BY prediction_at, horizon
UNION ALL SELECT 'PREDICTION', CAST(p.prediction_at AS VARCHAR), p.horizon, 'FEATURES_RECONSTRUCTIBLE', COUNT(*)
    FROM clean_predictions p JOIN feature_ready f ON f.prediction_id = p.prediction_id
    WHERE f.unresolved = 0 GROUP BY p.prediction_at, p.horizon
UNION ALL SELECT 'PREDICTION', CAST(p.prediction_at AS VARCHAR), p.horizon, f.metric, COUNT(*)
    FROM clean_predictions p JOIN feature_status f ON f.prediction_id = p.prediction_id
    GROUP BY p.prediction_at, p.horizon, f.metric
UNION ALL SELECT 'PREDICTION', CAST(p.prediction_at AS VARCHAR), p.horizon, 'FEATURE_LATER_ROWS', SUM(f.later_rows)
    FROM clean_predictions p JOIN feature_status f ON f.prediction_id = p.prediction_id
    GROUP BY p.prediction_at, p.horizon
UNION ALL SELECT 'LABEL', CAST(p.prediction_at AS VARCHAR), p.horizon, 'EXACT_KEY_ROWS',
    SUM(COALESCE(l.version_rows, 0))
    FROM clean_predictions p LEFT JOIN label_grain l
      ON l.entity_key = p.entity_key AND l.target_period = p.target_period AND l.horizon = p.horizon
    GROUP BY p.prediction_at, p.horizon
UNION ALL SELECT 'LABEL', CAST(p.prediction_at AS VARCHAR), p.horizon, 'OTHER_PERIOD_OR_HORIZON_ROWS',
    SUM(COALESCE(e.version_rows, 0) - COALESCE(l.version_rows, 0))
    FROM clean_predictions p LEFT JOIN label_entity e ON e.entity_key = p.entity_key
    LEFT JOIN label_grain l
      ON l.entity_key = p.entity_key AND l.target_period = p.target_period AND l.horizon = p.horizon
    GROUP BY p.prediction_at, p.horizon
UNION ALL SELECT 'WINDOW', phase, '', 'CANDIDATES', candidate_rows FROM window_metrics
UNION ALL SELECT 'WINDOW', phase, '', 'ELIGIBLE', eligible FROM window_metrics
UNION ALL SELECT 'WINDOW', phase, '', 'UNRESOLVED_FEATURES', unresolved_features FROM window_metrics
UNION ALL SELECT 'WINDOW', phase, '', label_status, COUNT(*) FROM scored GROUP BY phase, label_status
ORDER BY section, dimension_1, dimension_2, metric;
