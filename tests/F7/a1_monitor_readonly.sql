-- Execute with R_AUDITOR / WH_PC4. This query only reads the three V1 views
-- authorized for A1. The O2 control and M2 validation measure separate inputs.
WITH control AS (
    SELECT COUNT(*) AS row_count,
           COUNT_IF(PUBLICATION_SCOPE = 'CONTROL' AND STATUS = 'PUBLISHED'
                    AND USE_STATUS = 'EXPERIMENTAL') AS valid_rows,
           MAX(GENERATED_AT) AS generated_at
    FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
), population AS (
    SELECT COUNT(*) AS manifest_rows, MAX(EXPECTED_COHORT_ENTITIES) AS expected_n
    FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_METADATA_V1
    WHERE DATASET_VERSION = 'm1-liab-v1' AND INPUT_CUT = 'm2-savings-ordinal-v1'
      AND COHORT_ID = 7 AND AUTHORIZED_PHASE = 'VALIDATION'
      AND MONTH_FROM = 9 AND MONTH_TO = 11
), windows AS (
    SELECT MAX(IFF(RELATIVE_MONTH = 11, SAVINGS_INDEX, NULL)) AS level_at_anchor,
           MAX(IFF(RELATIVE_MONTH = 10, SAVINGS_INDEX, NULL)) AS prior_level,
           MAX(SAVINGS_INDEX) - MIN(SAVINGS_INDEX) AS savings_range
    FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V1
    WHERE COHORT_ID = 7 AND RELATIVE_MONTH IN (9, 10, 11)
      AND ENTITY_KEY IS NOT NULL
    GROUP BY ENTITY_KEY
    HAVING COUNT(*) = 3 AND COUNT(DISTINCT RELATIVE_MONTH) = 3
       AND COUNT(SAVINGS_INDEX) = 3
), scored AS (
    -- Frozen m2-savings-segmentation-v1. Read the artifact coefficients instead
    -- of recomputing parameters on BUILD, VALIDATION or the reserved cohort.
    SELECT (level_at_anchor - 3.201352133) * 0.892597158
         + (level_at_anchor - prior_level - 0.01573919292) * 1.86407524
         - (savings_range - 0.4693991381) * 1.654288295 AS composite
    FROM windows
), shares AS (
    SELECT COUNT(*) AS eligible_n,
           COUNT_IF(composite <= -0.1845396022) / NULLIF(COUNT(*), 0) AS low_share,
           COUNT_IF(composite > -0.1845396022 AND composite <= 0.9375271839)
               / NULLIF(COUNT(*), 0) AS mid_share,
           COUNT_IF(composite > 0.9375271839) / NULLIF(COUNT(*), 0) AS high_share
    FROM scored
), measurements AS (
    SELECT IFF(row_count = 1 AND valid_rows = 1 AND generated_at <= SYSDATE(),
               DATEDIFF(minute, generated_at, SYSDATE()), NULL) AS age_minutes,
           IFF(manifest_rows = 1 AND eligible_n <= expected_n,
               100.0 * eligible_n / NULLIF(expected_n, 0), NULL) AS coverage_pct,
           IFF(manifest_rows = 1 AND eligible_n BETWEEN 1 AND expected_n,
               100.0 * GREATEST(ABS(COALESCE(low_share, 0) - 0.3492),
                                ABS(COALESCE(mid_share, 0) - 0.3196),
                                ABS(COALESCE(high_share, 0) - 0.3312)), NULL) AS drift_pp,
           row_count AS control_rows, expected_n, eligible_n,
           COALESCE(low_share, 0) AS low_share, COALESCE(mid_share, 0) AS mid_share,
           COALESCE(high_share, 0) AS high_share
    FROM control CROSS JOIN population CROSS JOIN shares
)
SELECT CURRENT_TIMESTAMP() AS checked_at, control_rows, expected_n, eligible_n,
       age_minutes, coverage_pct, drift_pp,
       IFF(eligible_n > 0, low_share, NULL) AS low_share,
       IFF(eligible_n > 0, mid_share, NULL) AS mid_share,
       IFF(coverage_pct IS NULL, 'BLOCKED', IFF(coverage_pct < 95, 'ALERT', 'OK')) AS coverage_state,
       IFF(age_minutes IS NULL, 'BLOCKED', IFF(age_minutes > 1440, 'ALERT', 'OK')) AS freshness_state,
       IFF(drift_pp IS NULL, 'BLOCKED', IFF(drift_pp > 10, 'ALERT', 'OK')) AS drift_state,
       IFF(eligible_n > 0, high_share, NULL) AS high_share
FROM measurements;
