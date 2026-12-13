-- R4c · auditoría de solo lectura de cobertura A1 y participaciones de segmento.
-- Denominadores independientes de lo publicado: M1 desde su interfaz de scoring,
-- M2 desde la interfaz de ahorro y su metadata. No escribe ni publica.

SELECT metric, n
FROM (
  SELECT 'M1_PUBLISHED' AS metric, COUNT(*) AS n
  FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL
  WHERE model_task = 'M1'
  UNION ALL
  SELECT 'M2_PUBLISHED', COUNT(*)
  FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL
  WHERE model_task = 'M2'
  UNION ALL
  SELECT 'M1_ELIGIBLE', COUNT(*)
  FROM EXAMEN_G9.DEV_I1.V_M1_SCORING_INPUT
  WHERE cohort_id = 7 AND relative_month = 11 AND dataset_version = 'm1-liab-v1'
  UNION ALL
  SELECT 'M2_EXPECTED_COHORT', MAX(expected_cohort_entities)
  FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_METADATA_V1
  WHERE cohort_id = 7 AND input_cut = 'm2-savings-ordinal-v1'
  UNION ALL
  SELECT 'M2_ELIGIBLE_3M', COUNT(*)
  FROM (
    SELECT entity_key
    FROM EXAMEN_G9.DEV_I1.V_M2_SAVINGS_INPUT_V1
    WHERE cohort_id = 7 AND relative_month BETWEEN 9 AND 11
    GROUP BY entity_key
    HAVING COUNT(DISTINCT relative_month) = 3
       AND COUNT_IF(savings_index IS NOT NULL) = 3
  )
)
ORDER BY metric;

SELECT
  model_task,
  result_label AS segment,
  COUNT(*) AS n,
  ROUND(COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY model_task), 6) AS share
FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL
WHERE model_task = 'M2'
GROUP BY model_task, result_label
ORDER BY segment;
