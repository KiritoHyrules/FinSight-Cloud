-- O2 · vistas de consumo y control.
-- I3 consume EXACTAMENTE la publicación referenciada por O2_PREDICTIVE_POINTER
-- (pointer_scope='CONSUMER'). La vista resuelve la publicación por JOIN directo
-- contra publication_id + operation_id del puntero; NO elige por fecha. Restaurar
-- el puntero a una publicación anterior (V2 -> V1) devuelve esa publicación exacta.
-- Fail-closed: si el puntero está vacío, en GOVERNED_EMPTY o ambiguo (más de una
-- fila para el alcance), la vista devuelve 0 filas.
-- Contrato G1: status='PUBLISHED'; use_status='OPERATIVE' para consumo.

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
  p.result_kind,
  p.result_num,
  p.result_label,
  p.score,
  p.status,
  p.use_status,
  p.input_hash
FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED p
JOIN active_pointer ptr
  ON p.publication_id = ptr.publication_id
 AND p.operation_id = ptr.operation_id
WHERE p.publication_scope = 'CONSUMER'
  AND p.status = 'PUBLISHED'
  AND p.use_status = 'OPERATIVE';

-- Alias de compatibilidad para consumidores que ya usan el nombre anterior.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_APPROVED AS
SELECT * FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE;

-- Vista de control: no es interfaz de consumo. Permite auditar la publicación
-- sintética vigente apuntada por el puntero CONTROL. Resuelve por JOIN directo
-- contra publication_id + operation_id del puntero (no por fecha) y es fail-closed
-- si el puntero CONTROL está vacío, en GOVERNED_EMPTY o ambiguo.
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
 AND p.operation_id = ptr.operation_id
WHERE p.publication_scope = 'CONTROL';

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

-- Catálogo de salidas experimentales M1/M2 en el canal CONTROL/EXPERIMENTAL.
-- No es interfaz de consumo: no lo lee la app y no contamina V_O2_PUBLISHED_OPERATIVE.
-- Expone el historial de publicaciones CONTROL experimentales para que M1 y M2 puedan
-- registrarse/exponerse sin mezclarse con el fixture de control X0. Las filas X0 se
-- identifican por su dataset_version 'X0-%' y permanecen solo en V_O2_PUBLISHED_CONTROL.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_EXPERIMENTAL_PUBLISHED AS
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
WHERE p.publication_scope = 'CONTROL'
  AND p.status = 'PUBLISHED'
  AND p.use_status = 'EXPERIMENTAL'
  AND p.dataset_version NOT LIKE 'X0-%';
