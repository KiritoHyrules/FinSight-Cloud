-- Set M1_PUBLICATION_ID, M2_PUBLICATION_ID and M1_EXPECTED_ROWS from the O2 manifest.
-- Run as R_AUDITOR against the current experimental publications. Returns aggregates only.
WITH selected AS (
    SELECT p.*
    FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL p
    WHERE p.publication_id IN ($M1_PUBLICATION_ID, $M2_PUBLICATION_ID)
), checked AS (
    SELECT *,
           COALESCE(
               publication_scope = 'EXPERIMENTAL_ORDINAL'
               AND instant_kind = 'ORDINAL_EXPERIMENTAL'
               AND status = 'PUBLISHED'
               AND use_status = 'EXPERIMENTAL'
               AND prediction_at IS NULL
               AND axis_version = 'ordinal-cohort-month/v1'
               AND prediction_cohort IS NOT NULL
               AND prediction_month IS NOT NULL
               AND (
                   (publication_id = $M1_PUBLICATION_ID AND model_task = 'M1'
                    AND horizon = 'P1M' AND result_kind = 'QUANTITATIVE'
                    AND result_num IS NOT NULL)
                   OR
                   (publication_id = $M2_PUBLICATION_ID AND model_task = 'M2'
                    AND horizon = 'ASSIGN' AND result_kind = 'SEGMENT'
                    AND model_version = 'm2-savings-segmentation-v1'
                    AND dataset_version = 'm1-liab-v1'
                    AND input_cut = 'm2-savings-ordinal-v1'
                    AND prediction_cohort = 7 AND prediction_month = 11
                    AND result_label IN ('INDEX_LOW', 'INDEX_MID', 'INDEX_HIGH'))
               ), FALSE
           ) AS valid_row
    FROM selected
), totals AS (
    SELECT COUNT(CASE WHEN publication_id = $M1_PUBLICATION_ID THEN 1 END) AS m1_rows,
           COUNT(CASE WHEN publication_id = $M2_PUBLICATION_ID THEN 1 END) AS m2_rows,
           COUNT(CASE WHEN NOT valid_row THEN 1 END) AS invalid_rows,
           COUNT(*) - COUNT(DISTINCT publication_id, model_task, model_version, entity_key,
                            axis_version, prediction_cohort, prediction_month, horizon)
               AS duplicate_or_incomplete_keys,
           MAX(CASE WHEN publication_id = $M1_PUBLICATION_ID THEN generated_at END) AS m1_generated_at,
           MAX(CASE WHEN publication_id = $M2_PUBLICATION_ID THEN generated_at END) AS m2_generated_at
    FROM checked
)
SELECT CURRENT_TIMESTAMP() AS checked_at,
       m1_rows, $M1_EXPECTED_ROWS AS m1_expected_rows,
       m2_rows, 84220 AS m2_expected_rows, invalid_rows, duplicate_or_incomplete_keys,
       m1_generated_at, m2_generated_at,
       CASE
           WHEN $M1_PUBLICATION_ID IS NULL OR $M2_PUBLICATION_ID IS NULL
             OR $M1_EXPECTED_ROWS IS NULL OR $M1_EXPECTED_ROWS <= 0 THEN 'BLOCKED'
           WHEN $M1_PUBLICATION_ID = $M2_PUBLICATION_ID
             OR invalid_rows > 0 OR duplicate_or_incomplete_keys > 0 THEN 'FAIL'
           WHEN m1_rows = 0 OR m2_rows = 0 THEN 'BLOCKED'
           WHEN m1_rows <> $M1_EXPECTED_ROWS OR m2_rows <> 84220 THEN 'FAIL'
           ELSE 'PASS'
       END AS coexistence_result
FROM totals;
