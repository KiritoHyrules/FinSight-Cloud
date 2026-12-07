-- O2 · vistas de consumo y control.
-- I3 consume exclusivamente V_O2_PUBLISHED_APPROVED: solo PUBLICADOS, aprobados
-- y de alcance CONSUMER. Los candidatos y el control sintético X0 quedan fuera.

CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_APPROVED AS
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
FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
WHERE status = 'PUBLISHED'
  AND use_status = 'APPROVED'
  AND publication_scope = 'CONSUMER';

-- Vista de control: no es interfaz de consumo. Permite auditar publicaciones sintéticas
-- y comprobar que X0 no se filtra a la vista aprobada.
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
