-- O2 · objetos base de publicación (solo EXAMEN_G9.DEV_I2).
-- Datos exclusivamente sintéticos de control. No contiene secretos, QIDs ni datos reales.
-- Snowflake no garantiza la aplicación de CHECK/PK/UNIQUE: los procedimientos validan
-- explícitamente nulabilidad, estado, huella y duplicados antes de escribir.

-- Traza auxiliar de operaciones aplicadas. La fuente de idempotencia es la unión
-- de O2_SCORING_CANDIDATE y O2_SCORING_PUBLISHED; este registro no decide no-op.
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY (
  operation_id        VARCHAR       NOT NULL,
  payload_hash        VARCHAR       NOT NULL,
  run_id              VARCHAR       NOT NULL,
  model_task          VARCHAR       NOT NULL,
  model_version       VARCHAR       NOT NULL,
  entity_key          VARCHAR       NOT NULL,
  prediction_at       TIMESTAMP_NTZ,
  horizon             VARCHAR       NOT NULL,
  input_cut           VARCHAR       NOT NULL,
  dataset_version     VARCHAR       NOT NULL,
  instant_kind        VARCHAR       DEFAULT 'DATE_VERIFIED',
  axis_version        VARCHAR,
  prediction_cohort   NUMBER,
  prediction_month    NUMBER,
  input_hash          VARCHAR       NOT NULL,
  first_seen_at       TIMESTAMP_NTZ NOT NULL
);

-- Candidatos: estado CANDIDATE + uso EXPERIMENTAL. Nunca consumidos por I3.
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE (
  record_id           VARCHAR       NOT NULL,
  run_id              VARCHAR       NOT NULL,
  operation_id        VARCHAR       NOT NULL,
  model_task          VARCHAR       NOT NULL,
  model_version       VARCHAR       NOT NULL,
  entity_key          VARCHAR       NOT NULL,
  prediction_at       TIMESTAMP_NTZ,
  horizon             VARCHAR       NOT NULL,
  input_cut           VARCHAR       NOT NULL,
  dataset_version     VARCHAR       NOT NULL,
  generated_at        TIMESTAMP_NTZ NOT NULL,
  instant_kind        VARCHAR       DEFAULT 'DATE_VERIFIED',
  axis_version        VARCHAR,
  prediction_cohort   NUMBER,
  prediction_month    NUMBER,
  result_kind         VARCHAR       NOT NULL,
  result_num          FLOAT,
  result_label        VARCHAR,
  score               FLOAT,
  status              VARCHAR       NOT NULL,
  use_status          VARCHAR       NOT NULL,
  input_hash          VARCHAR       NOT NULL,
  payload_hash        VARCHAR       NOT NULL,
  created_at          TIMESTAMP_NTZ NOT NULL,
  CONSTRAINT O2_CAND_STATUS_CHK CHECK (status = 'CANDIDATE'),
  CONSTRAINT O2_CAND_USE_CHK CHECK (use_status = 'EXPERIMENTAL'),
  CONSTRAINT O2_CAND_KIND_CHK CHECK (result_kind IN ('QUANTITATIVE', 'CLASS', 'SEGMENT'))
);

-- Publicados: historial inmutable. publication_scope separa consumo real (CONSUMER),
-- control sintético X0 (CONTROL) y experimental ordinal (EXPERIMENTAL_ORDINAL);
-- solo CONSUMER puede llegar a la vista de I3.
-- Contrato G1: status='PUBLISHED'; use_status IN ('OPERATIVE','EXPERIMENTAL').
-- CONSUMER operativo usa OPERATIVE; CONTROL (X0) y EXPERIMENTAL_ORDINAL usan EXPERIMENTAL.
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED (
  publication_id          VARCHAR       NOT NULL,
  publication_scope       VARCHAR       NOT NULL,
  supersedes_operation_id VARCHAR,
  run_id                  VARCHAR       NOT NULL,
  operation_id            VARCHAR       NOT NULL,
  model_task              VARCHAR       NOT NULL,
  model_version           VARCHAR       NOT NULL,
  entity_key              VARCHAR       NOT NULL,
  prediction_at           TIMESTAMP_NTZ,
  horizon                 VARCHAR       NOT NULL,
  input_cut               VARCHAR       NOT NULL,
  dataset_version         VARCHAR       NOT NULL,
  generated_at            TIMESTAMP_NTZ NOT NULL,
  instant_kind            VARCHAR       DEFAULT 'DATE_VERIFIED',
  axis_version            VARCHAR,
  prediction_cohort       NUMBER,
  prediction_month        NUMBER,
  result_kind             VARCHAR       NOT NULL,
  result_num              FLOAT,
  result_label            VARCHAR,
  score                   FLOAT,
  status                  VARCHAR       NOT NULL,
  use_status              VARCHAR       NOT NULL,
  input_hash              VARCHAR       NOT NULL,
  payload_hash            VARCHAR       NOT NULL,
  published_at            TIMESTAMP_NTZ NOT NULL,
  created_at              TIMESTAMP_NTZ NOT NULL,
  CONSTRAINT O2_PUB_SCOPE_CHK CHECK (publication_scope IN ('CONSUMER', 'CONTROL', 'EXPERIMENTAL_ORDINAL')),
  CONSTRAINT O2_PUB_STATUS_CHK CHECK (status = 'PUBLISHED'),
  CONSTRAINT O2_PUB_USE_CHK CHECK (use_status IN ('OPERATIVE', 'EXPERIMENTAL'))
);

-- Auditoría de intentos: append-only. Registra no-op, colisión, bloqueo, publicación
-- y restauración gobernada del puntero. Los campos de restauración permiten reconstruir
-- actor/rol, alcance, publicación/operación anterior y nueva, y el motivo de la acción.
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT (
  audit_id               VARCHAR       NOT NULL,
  occurred_at            TIMESTAMP_NTZ NOT NULL,
  actor                  VARCHAR       NOT NULL,
  actor_role             VARCHAR       NOT NULL,
  operation_id           VARCHAR       NOT NULL,
  run_id                 VARCHAR,
  model_task             VARCHAR,
  entity_key             VARCHAR,
  payload_hash           VARCHAR,
  existing_payload_hash  VARCHAR,
  outcome                VARCHAR       NOT NULL,
  target_stage           VARCHAR,
  detail                 VARCHAR
);

-- Migración idempotente de auditoría para restauraciones gobernadas.
ALTER TABLE EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
  ADD COLUMN IF NOT EXISTS pointer_scope VARCHAR;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
  ADD COLUMN IF NOT EXISTS previous_publication_id VARCHAR;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
  ADD COLUMN IF NOT EXISTS new_publication_id VARCHAR;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
  ADD COLUMN IF NOT EXISTS previous_operation_id VARCHAR;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
  ADD COLUMN IF NOT EXISTS is_restoration BOOLEAN;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
  ADD COLUMN IF NOT EXISTS restore_motive VARCHAR;

-- Puntero de continuidad BI: separado del puntero predictivo.
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I2.O2_CONTINUITY_POINTER (
  pointer_name   VARCHAR       NOT NULL,
  continuity_cut VARCHAR       NOT NULL,
  attempt_id     VARCHAR,
  lock_version   NUMBER,
  source_object  VARCHAR       NOT NULL,
  observed_at    TIMESTAMP_NTZ NOT NULL,
  updated_at     TIMESTAMP_NTZ NOT NULL
);

-- Puntero de publicación predictiva: independiente del descriptivo/BI.
-- pointer_scope separa el puntero vigente de consumo (CONSUMER) del de control
-- sintético (CONTROL). Cada alcance conserva su propia referencia y lock_version.
-- Identificador exacto de la publicación vigente: `publication_id` (id único de la
-- promoción) junto con `operation_id` (clave lógica de la operación). Las vistas de
-- consumo/control resuelven la publicación por JOIN directo a esos dos valores; no
-- por fecha. Ambos se llenan al publicar, para CONSUMER y para CONTROL.
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER (
  pointer_name       VARCHAR       NOT NULL,
  pointer_scope      VARCHAR,
  pointer_state      VARCHAR       NOT NULL,
  publication_scope  VARCHAR,
  operation_id       VARCHAR,
  publication_id     VARCHAR,
  model_task         VARCHAR,
  model_version      VARCHAR,
  input_cut          VARCHAR,
  dataset_version    VARCHAR,
  publication_status VARCHAR,
  use_status         VARCHAR,
  published_at       TIMESTAMP_NTZ,
  updated_at         TIMESTAMP_NTZ NOT NULL,
  lock_version       NUMBER        NOT NULL
);

-- Migración idempotente para instalaciones previas a G1/I3:
-- 1) agrega pointer_scope al puntero predictivo y lo separa por alcance;
-- 2) reemplaza el CHECK obsoleto use_status='APPROVED' por OPERATIVE/EXPERIMENTAL.
ALTER TABLE EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
  ADD COLUMN IF NOT EXISTS pointer_scope VARCHAR;

UPDATE EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
SET pointer_scope = COALESCE(publication_scope, 'CONSUMER')
WHERE pointer_scope IS NULL;

-- Coexistencia M1/M2 en el alcance EXPERIMENTAL_ORDINAL.
-- El puntero experimental se identifica por (pointer_scope='EXPERIMENTAL_ORDINAL',
-- model_task): hay una fila vigente por tarea, de modo que publicar M2 no desplaza la
-- fila de M1 ni viceversa. CONSUMER y CONTROL conservan una única fila por alcance.
-- Las filas heredadas sin model_task se clasifican desde su publicación apuntada; las
-- filas vacías heredadas se retiran al sembrar los punteros por tarea en 06.
MERGE INTO EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER p
USING (
  SELECT publication_id, MAX(model_task) AS model_task
  FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  WHERE publication_scope = 'EXPERIMENTAL_ORDINAL'
  GROUP BY publication_id
) s
  ON p.pointer_name = 'PREDICTIVE'
 AND p.pointer_scope = 'EXPERIMENTAL_ORDINAL'
 AND p.model_task IS NULL
 AND p.publication_id = s.publication_id
WHEN MATCHED THEN UPDATE SET model_task = s.model_task;

CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I2.O2_ENSURE_PUB_USE_CHECK()
RETURNS VARCHAR
LANGUAGE SQL
AS $$
BEGIN
  BEGIN
    ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
      DROP CONSTRAINT O2_PUB_USE_CHK;
  EXCEPTION
    WHEN OTHER THEN NULL;
  END;
  ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
    ADD CONSTRAINT O2_PUB_USE_CHK
    CHECK (use_status IN ('OPERATIVE', 'EXPERIMENTAL')) ENABLE NOVALIDATE;
  RETURN 'OK';
END;
$$;

CALL EXAMEN_G9.DEV_I2.O2_ENSURE_PUB_USE_CHECK();

DROP PROCEDURE EXAMEN_G9.DEV_I2.O2_ENSURE_PUB_USE_CHECK();

-- Migración idempotente para la ruta ordinal experimental (contratos/ORDINAL_EXTENSION.md):
-- prediction_at deja de ser obligatorio (NULL en identidad ordinal) y se agrega la
-- identidad ordinal. Los datos previos de v0.1 quedan como DATE_VERIFIED.
ALTER TABLE EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY
  ALTER COLUMN prediction_at DROP NOT NULL;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
  ALTER COLUMN prediction_at DROP NOT NULL;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  ALTER COLUMN prediction_at DROP NOT NULL;

ALTER TABLE EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY
  ADD COLUMN IF NOT EXISTS instant_kind VARCHAR;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY
  ADD COLUMN IF NOT EXISTS axis_version VARCHAR;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY
  ADD COLUMN IF NOT EXISTS prediction_cohort NUMBER;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY
  ADD COLUMN IF NOT EXISTS prediction_month NUMBER;

ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
  ADD COLUMN IF NOT EXISTS instant_kind VARCHAR;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
  ADD COLUMN IF NOT EXISTS axis_version VARCHAR;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
  ADD COLUMN IF NOT EXISTS prediction_cohort NUMBER;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
  ADD COLUMN IF NOT EXISTS prediction_month NUMBER;

ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  ADD COLUMN IF NOT EXISTS instant_kind VARCHAR;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  ADD COLUMN IF NOT EXISTS axis_version VARCHAR;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  ADD COLUMN IF NOT EXISTS prediction_cohort NUMBER;
ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  ADD COLUMN IF NOT EXISTS prediction_month NUMBER;

UPDATE EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY
SET instant_kind = 'DATE_VERIFIED' WHERE instant_kind IS NULL;
UPDATE EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
SET instant_kind = 'DATE_VERIFIED' WHERE instant_kind IS NULL;
UPDATE EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
SET instant_kind = 'DATE_VERIFIED' WHERE instant_kind IS NULL;

-- Amplía el CHECK de alcance para incluir EXPERIMENTAL_ORDINAL sin validar el historial
-- previo (que solo contiene CONSUMER/CONTROL).
CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I2.O2_ENSURE_PUB_SCOPE_CHECK()
RETURNS VARCHAR
LANGUAGE SQL
AS $$
BEGIN
  BEGIN
    ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
      DROP CONSTRAINT O2_PUB_SCOPE_CHK;
  EXCEPTION
    WHEN OTHER THEN NULL;
  END;
  ALTER TABLE EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
    ADD CONSTRAINT O2_PUB_SCOPE_CHK
    CHECK (publication_scope IN ('CONSUMER', 'CONTROL', 'EXPERIMENTAL_ORDINAL')) ENABLE NOVALIDATE;
  RETURN 'OK';
END;
$$;

CALL EXAMEN_G9.DEV_I2.O2_ENSURE_PUB_SCOPE_CHECK();

DROP PROCEDURE EXAMEN_G9.DEV_I2.O2_ENSURE_PUB_SCOPE_CHECK();
