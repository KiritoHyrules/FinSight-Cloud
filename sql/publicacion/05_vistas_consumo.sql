-- O2 · vistas de consumo, control y experimental ordinal.
-- Cada vista resuelve EXCLUSIVAMENTE el puntero de su alcance:
--   V_O2_PUBLISHED_OPERATIVE            -> pointer_scope='CONSUMER'
--   V_O2_PUBLISHED_CONTROL              -> pointer_scope='CONTROL' (X0)
--   V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL -> pointer_scope='EXPERIMENTAL_ORDINAL' por model_task
-- Las vistas unen por `publication_id` (no solo por operation_id) para devolver TODAS
-- las entidades de una publicación multi-entidad. Fail-closed: si el puntero del
-- alcance está vacío, en GOVERNED_EMPTY o es ambiguo, la vista devuelve 0 filas.

CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE AS
WITH active_pointer AS (
  SELECT publication_id, operation_id
  FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
  WHERE pointer_name = 'PREDICTIVE'
    AND pointer_scope = 'CONSUMER'
    AND pointer_state = 'GOVERNED_PUBLICATION'
    AND publication_id IS NOT NULL
    AND operation_id IS NOT NULL
  QUALIFY COUNT(*) OVER () = 1
)
SELECT
  p.publication_id,
  p.publication_scope,
  p.supersedes_operation_id,
  p.run_id,
  p.operation_id,
  p.model_task,
  p.model_version,
  p.entity_key,
  p.prediction_at,
  p.horizon,
  p.input_cut,
  p.dataset_version,
  p.generated_at,
  p.instant_kind,
  p.axis_version,
  p.prediction_cohort,
  p.prediction_month,
  p.result_kind,
  p.result_num,
  p.result_label,
  p.score,
  p.status,
  p.use_status,
  p.input_hash,
  p.payload_hash,
  p.published_at
FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED p
JOIN active_pointer ptr
  ON p.publication_id = ptr.publication_id
WHERE p.publication_scope = 'CONSUMER'
  AND p.status = 'PUBLISHED'
  AND p.use_status = 'OPERATIVE';

-- Alias de compatibilidad para consumidores que ya usan el nombre anterior.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_APPROVED AS
SELECT * FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE;

-- Vista de control: exclusiva del fixture sintético X0 (CONTROL + DATE_VERIFIED +
-- dataset 'X0-%'). Resuelve por JOIN directo contra el publication_id del puntero
-- CONTROL y es fail-closed si el puntero está vacío, en GOVERNED_EMPTY o ambiguo.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL AS
WITH active_pointer AS (
  SELECT publication_id, operation_id
  FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
  WHERE pointer_name = 'PREDICTIVE'
    AND pointer_scope = 'CONTROL'
    AND pointer_state = 'GOVERNED_PUBLICATION'
    AND publication_id IS NOT NULL
    AND operation_id IS NOT NULL
  QUALIFY COUNT(*) OVER () = 1
)
SELECT
  p.publication_id,
  p.publication_scope,
  p.supersedes_operation_id,
  p.run_id,
  p.operation_id,
  p.model_task,
  p.model_version,
  p.entity_key,
  p.prediction_at,
  p.horizon,
  p.input_cut,
  p.dataset_version,
  p.generated_at,
  p.instant_kind,
  p.axis_version,
  p.prediction_cohort,
  p.prediction_month,
  p.result_kind,
  p.result_num,
  p.result_label,
  p.score,
  p.status,
  p.use_status,
  p.input_hash,
  p.payload_hash,
  p.published_at
FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED p
JOIN active_pointer ptr
  ON p.publication_id = ptr.publication_id
WHERE p.publication_scope = 'CONTROL'
  AND p.instant_kind = 'DATE_VERIFIED'
  AND p.dataset_version LIKE 'X0-%';

-- Vista experimental ordinal (nombre exacto del contrato 91ce30e). Resuelve el puntero
-- EXPERIMENTAL_ORDINAL por (model_task, publication_id): M1 y M2 coexisten como filas
-- de puntero distintas y la vista devuelve simultáneamente la última publicación
-- gobernada vigente de cada tarea. Es fail-closed por tarea si su fila falta o es
-- ambigua. Exige use_status='EXPERIMENTAL', instant_kind='ORDINAL_EXPERIMENTAL' y el
-- axis_version canónico; entrega prediction_at NULL (la identidad va en axis_version,
-- prediction_cohort y prediction_month). Devuelve todas las entidades de cada publicación.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL AS
WITH active_pointer AS (
  SELECT model_task, publication_id, operation_id
  FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
  WHERE pointer_name = 'PREDICTIVE'
    AND pointer_scope = 'EXPERIMENTAL_ORDINAL'
    AND pointer_state = 'GOVERNED_PUBLICATION'
    AND model_task IS NOT NULL
    AND publication_id IS NOT NULL
    AND operation_id IS NOT NULL
  QUALIFY COUNT(*) OVER (PARTITION BY model_task) = 1
)
SELECT
  p.publication_id,
  p.publication_scope,
  p.supersedes_operation_id,
  p.run_id,
  p.operation_id,
  p.model_task,
  p.model_version,
  p.entity_key,
  p.prediction_at,
  p.horizon,
  p.input_cut,
  p.dataset_version,
  p.generated_at,
  p.instant_kind,
  p.axis_version,
  p.prediction_cohort,
  p.prediction_month,
  p.result_kind,
  p.result_num,
  p.result_label,
  p.score,
  p.status,
  p.use_status,
  p.input_hash,
  p.payload_hash,
  p.published_at
FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED p
JOIN active_pointer ptr
  ON p.publication_id = ptr.publication_id
 AND p.model_task = ptr.model_task
WHERE p.publication_scope = 'EXPERIMENTAL_ORDINAL'
  AND p.status = 'PUBLISHED'
  AND p.use_status = 'EXPERIMENTAL'
  AND p.instant_kind = 'ORDINAL_EXPERIMENTAL'
  AND p.axis_version = 'ordinal-cohort-month/v1';

-- Alias de compatibilidad solicitado: apunta solo al puntero experimental ordinal.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_EXPERIMENTAL_PUBLISHED AS
SELECT * FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL;

-- Catálogo histórico de publicaciones (no depende de punteros): acredita la
-- independencia entre CONSUMER (operativo), CONTROL (X0) y EXPERIMENTAL_ORDINAL.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLICATION_HISTORY AS
SELECT
  publication_id,
  publication_scope,
  supersedes_operation_id,
  run_id,
  operation_id,
  model_task,
  model_version,
  entity_key,
  prediction_at,
  horizon,
  input_cut,
  dataset_version,
  generated_at,
  instant_kind,
  axis_version,
  prediction_cohort,
  prediction_month,
  result_kind,
  result_num,
  result_label,
  score,
  status,
  use_status,
  input_hash,
  payload_hash,
  published_at,
  created_at
FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED;

-- Alias en español del esquema canónico solicitado, solo para candidatos.
-- El almacenamiento físico conserva los nombres del contrato COMMON.md.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_CANDIDATO_CANONICO AS
SELECT
  model_task      AS tarea,
  model_version   AS modelo_version,
  entity_key      AS entidad,
  prediction_at   AS instante,
  horizon         AS horizonte,
  input_cut       AS corte,
  instant_kind,
  axis_version,
  prediction_cohort,
  prediction_month,
  result_kind,
  result_num,
  result_label,
  score,
  status,
  use_status,
  run_id,
  operation_id,
  dataset_version,
  generated_at,
  input_hash
FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE;
