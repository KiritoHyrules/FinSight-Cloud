-- O2 · vistas de consumo y control.
-- I3 consume la publicación vigente de alcance CONSUMER. La vista cruza contra
-- O2_PREDICTIVE_POINTER (pointer_scope='CONSUMER') como compuerta de gobierno,
-- elige la versión más reciente por clave lógica y exige que esa versión sea
-- única antes de exponer filas. Las publicaciones reemplazadas (superseded)
-- nunca se muestran junto con la vigente.
-- Contrato G1: status='PUBLISHED'; use_status='OPERATIVE' para consumo.

CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE AS
WITH governed AS (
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
    p.input_hash,
    RANK() OVER (
      PARTITION BY p.model_task, p.model_version, p.entity_key, p.prediction_at, p.horizon
      ORDER BY p.published_at DESC, p.created_at DESC
    ) AS version_rank
  FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED p
  JOIN (
    SELECT MAX(1) AS governed_flag
    FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
    WHERE pointer_name = 'PREDICTIVE'
      AND pointer_scope = 'CONSUMER'
      AND pointer_state = 'GOVERNED_PUBLICATION'
  ) g
    ON g.governed_flag = 1
  WHERE p.publication_scope = 'CONSUMER'
    AND p.status = 'PUBLISHED'
    AND p.use_status = 'OPERATIVE'
)
SELECT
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
  result_kind,
  result_num,
  result_label,
  score,
  status,
  use_status,
  input_hash
FROM governed
WHERE version_rank = 1
QUALIFY COUNT(*) OVER (
  PARTITION BY model_task, model_version, entity_key, prediction_at, horizon
) = 1;

-- Alias de compatibilidad para consumidores que ya usan el nombre anterior.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_APPROVED AS
SELECT * FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE;

-- Vista de control: no es interfaz de consumo. Permite auditar publicaciones sintéticas
-- y comprobar que X0 no se filtra a la vista de consumo.
CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL AS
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
  result_kind,
  result_num,
  result_label,
  score,
  status,
  use_status,
  input_hash,
  payload_hash,
  published_at
FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
WHERE publication_scope = 'CONTROL';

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
