-- R4a · auditoría de solo lectura de payload_hash (ruta EXPERIMENTAL_ORDINAL).
-- No modifica filas ni punteros. La huella almacenada se generó con estado
-- 'CANDIDATE' y use_status 'EXPERIMENTAL'; la publicación conserva esa huella
-- al insertar status 'PUBLISHED'. Por eso la recomposición usa la semántica
-- candidata y valida la transición de estado por separado.
-- Ejecutar con la identidad individual de I2; guardar QID y salida en evidencia privada.

WITH recomputed AS (
  SELECT
    model_task,
    publication_id,
    status,
    use_status,
    payload_hash,
    EXAMEN_G9.DEV_I2.O2_CANONICAL_PAYLOAD_HASH_ORDINAL(
      model_task, model_version, entity_key, axis_version,
      prediction_cohort, prediction_month, horizon, input_cut,
      dataset_version, result_kind, result_num, result_label, score,
      'CANDIDATE', 'EXPERIMENTAL', input_hash
    ) AS recomputed_hash
  FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL
),
per_task AS (
  SELECT
    model_task,
    COUNT(*) AS rows_checked,
    COUNT(DISTINCT publication_id) AS publications,
    COALESCE(COUNT_IF(payload_hash IS NULL), 0) AS null_stored,
    COALESCE(COUNT_IF(recomputed_hash IS NULL), 0) AS null_recomputed,
    COALESCE(COUNT_IF(payload_hash IS DISTINCT FROM recomputed_hash), 0) AS mismatches,
    COALESCE(COUNT_IF(status IS DISTINCT FROM 'PUBLISHED'), 0) AS invalid_status,
    COALESCE(COUNT_IF(use_status IS DISTINCT FROM 'EXPERIMENTAL'), 0) AS invalid_use_status
  FROM recomputed
  GROUP BY model_task
)
SELECT * FROM per_task
UNION ALL
SELECT
  'TOTAL',
  COUNT(*),
  COUNT(DISTINCT publication_id),
  COALESCE(COUNT_IF(payload_hash IS NULL), 0),
  COALESCE(COUNT_IF(recomputed_hash IS NULL), 0),
  COALESCE(COUNT_IF(payload_hash IS DISTINCT FROM recomputed_hash), 0),
  COALESCE(COUNT_IF(status IS DISTINCT FROM 'PUBLISHED'), 0),
  COALESCE(COUNT_IF(use_status IS DISTINCT FROM 'EXPERIMENTAL'), 0)
FROM recomputed
ORDER BY model_task;

-- Guarda explícita de cobertura de tareas: deben aparecer exactamente M1 y M2,
-- y ninguno de los dos totales por tarea puede ser cero. El CTE se repite
-- porque el alcance de un WITH termina con su sentencia.
WITH recomputed AS (
  SELECT model_task
  FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL
)
SELECT
  'TASK_SET' AS check_name,
  COUNT(DISTINCT model_task) AS tasks,
  MAX(IFF(model_task = 'M1', 1, 0)) AS m1_present,
  MAX(IFF(model_task = 'M2', 1, 0)) AS m2_present,
  SUM(IFF(model_task = 'M1', 1, 0)) AS m1_rows,
  SUM(IFF(model_task = 'M2', 1, 0)) AS m2_rows
FROM recomputed;

-- Control negativo aislado: el mismo contrato debe detectar un cambio de
-- result_num. No toca filas reales ni punteros.
WITH fixture AS (
  SELECT column1 AS model_task, column2 AS model_version, column3 AS entity_key,
         column4 AS axis_version, column5 AS prediction_cohort, column6 AS prediction_month,
         column7 AS horizon, column8 AS input_cut, column9 AS dataset_version,
         column10 AS result_kind, column11 AS result_num, column12 AS result_label,
         column13 AS score, column14 AS input_hash
  FROM VALUES
    ('M1', 'demo-audit-v1', 'AUDIT-001', 'ordinal-cohort-month/v1', 7, 11, 'P1M',
     'audit-cut', 'audit-ds', 'QUANTITATIVE', 2.5, NULL, NULL, 'audit-input-hash'),
    ('M1', 'demo-audit-v1', 'AUDIT-001', 'ordinal-cohort-month/v1', 7, 11, 'P1M',
     'audit-cut', 'audit-ds', 'QUANTITATIVE', 2.6, NULL, NULL, 'audit-input-hash')
),
hashed AS (
  SELECT
    result_num,
    EXAMEN_G9.DEV_I2.O2_CANONICAL_PAYLOAD_HASH_ORDINAL(
      model_task, model_version, entity_key, axis_version,
      prediction_cohort, prediction_month, horizon, input_cut,
      dataset_version, result_kind, result_num, result_label, score,
      'CANDIDATE', 'EXPERIMENTAL', input_hash
    ) AS h
  FROM fixture
)
SELECT
  'NEGATIVE_CONTROL' AS check_name,
  COUNT(*) AS rows_checked,
  COUNT(DISTINCT h) AS distinct_hashes,
  IFF(COUNT(DISTINCT h) = 2, 1, 0) AS mismatch_detected
FROM hashed;
