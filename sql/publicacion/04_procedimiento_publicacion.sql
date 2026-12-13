-- O2 · publicación explícita desde candidato a publicado.
-- Historial inmutable: no se actualiza ninguna versión previa; la nueva fila referencia
-- la operación que reemplaza mediante supersedes_operation_id.
-- Alcances: CONSUMER (operativo), CONTROL (fixture sintético X0) y
-- EXPERIMENTAL_ORDINAL (M1/M2 experimentales ordinales, contrato 91ce30e).
-- La promoción se ejecuta en una transacción explícita: las filas publicadas y el
-- puntero del alcance se confirman juntos o se revierten juntos.
-- El puntero del alcance registra `publication_id` + `operation_id`; las vistas
-- resuelven por `publication_id` para conservar TODAS las entidades de la publicación.

-- Elimina la firma anterior de 3 argumentos para evitar sobrecarga ambigua con la
-- nueva firma que agrega parámetros opcionales de use_status y falla controlada.
DROP PROCEDURE IF EXISTS EXAMEN_G9.DEV_I2.O2_PUBLISH_CANDIDATE(VARCHAR, VARCHAR, TIMESTAMP_NTZ);

CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I2.O2_PUBLISH_CANDIDATE(
  P_OPERATION_ID      VARCHAR,
  P_PUBLICATION_SCOPE VARCHAR,
  P_PUBLISHED_AT      TIMESTAMP_NTZ,
  P_USE_STATUS        VARCHAR   DEFAULT NULL,
  P_SIMULATE_FAILURE  BOOLEAN   DEFAULT FALSE
)
RETURNS VARCHAR
LANGUAGE SQL
AS $$
DECLARE
  V_PUBLICATION_ID    VARCHAR;
  V_COUNT_PUB         NUMBER DEFAULT 0;
  V_COUNT_CAND        NUMBER DEFAULT 0;
  V_SUPERSEDES        VARCHAR;
  V_RUN_ID            VARCHAR;
  V_MODEL_TASK        VARCHAR;
  V_MODEL_VERSION     VARCHAR;
  V_ENTITY_KEY        VARCHAR;
  V_PREDICTION_AT     TIMESTAMP_NTZ;
  V_HORIZON           VARCHAR;
  V_INPUT_CUT         VARCHAR;
  V_DATASET_VERSION   VARCHAR;
  V_GENERATED_AT      TIMESTAMP_NTZ;
  V_INSTANT_KIND      VARCHAR;
  V_AXIS_VERSION      VARCHAR;
  V_PREDICTION_COHORT NUMBER;
  V_PREDICTION_MONTH  NUMBER;
  V_RESULT_KIND       VARCHAR;
  V_RESULT_NUM        FLOAT;
  V_RESULT_LABEL      VARCHAR;
  V_SCORE             FLOAT;
  V_STATUS            VARCHAR;
  V_USE_STATUS        VARCHAR;
  V_INPUT_HASH        VARCHAR;
  V_PAYLOAD_HASH      VARCHAR;
  V_RECOMPUTED_HASH   VARCHAR;
  V_PUBLISHED_AT      TIMESTAMP_NTZ;
  V_CREATED_AT        TIMESTAMP_NTZ;
  V_POINTER_UPDATED_AT TIMESTAMP_NTZ;
  V_PUB_USE_STATUS    VARCHAR;
  V_PREV_PUBLICATION_ID VARCHAR;
  V_PREV_OPERATION_ID   VARCHAR;
  V_AUDIT_ID          VARCHAR;
  V_AUDIT_AT          TIMESTAMP_NTZ;
  V_AUDIT_ACTOR       VARCHAR;
  V_AUDIT_ROLE        VARCHAR;
  V_SIMULATED_FAILURE EXCEPTION (-20001, 'simulated failure between publication insert and pointer update');
BEGIN
  IF (P_OPERATION_ID IS NULL OR P_PUBLICATION_SCOPE IS NULL
      OR P_PUBLICATION_SCOPE NOT IN ('CONSUMER', 'CONTROL', 'EXPERIMENTAL_ORDINAL')) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      COALESCE(:P_OPERATION_ID, 'INVALID-REQUEST'), NULL, NULL, NULL, NULL, NULL,
      'PUBLISH_BLOCKED', 'PUBLISHED', 'invalid publication request'
    );
    RETURN 'INVALID_REQUEST';
  END IF;

  IF (P_USE_STATUS IS NULL) THEN
    IF (P_PUBLICATION_SCOPE = 'CONSUMER') THEN
      V_PUB_USE_STATUS := 'OPERATIVE';
    ELSE
      V_PUB_USE_STATUS := 'EXPERIMENTAL';
    END IF;
  ELSE
    V_PUB_USE_STATUS := P_USE_STATUS;
  END IF;

  IF (V_PUB_USE_STATUS NOT IN ('OPERATIVE', 'EXPERIMENTAL')) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, NULL, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'use_status must be OPERATIVE or EXPERIMENTAL'
    );
    RETURN 'INVALID_REQUEST';
  END IF;

  IF (P_PUBLICATION_SCOPE <> 'CONSUMER' AND V_PUB_USE_STATUS <> 'EXPERIMENTAL') THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, NULL, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'control/experimental publications must use EXPERIMENTAL'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  -- Las salidas experimentales no pueden promoverse al canal de consumo: solo el
  -- canal de control/experimental las expone, sin contaminar V_O2_PUBLISHED_OPERATIVE.
  IF (P_PUBLICATION_SCOPE = 'CONSUMER' AND V_PUB_USE_STATUS <> 'OPERATIVE') THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, NULL, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'consumer publications must use OPERATIVE'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  SELECT COUNT(*)
    INTO :V_COUNT_PUB
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
    WHERE operation_id = :P_OPERATION_ID
      AND publication_scope = :P_PUBLICATION_SCOPE;

  IF (V_COUNT_PUB > 0) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, NULL, NULL, NULL, NULL, NULL, 'PUBLISH_NOOP', 'PUBLISHED',
      'publication already exists for this scope; no write'
    );
    RETURN 'IDEMPOTENT_NOOP';
  END IF;

  SELECT COUNT(*)
    INTO :V_COUNT_CAND
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
    WHERE operation_id = :P_OPERATION_ID;

  IF (V_COUNT_CAND = 0) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, NULL, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'candidate not found'
    );
    RETURN 'CANDIDATE_NOT_FOUND';
  END IF;

  IF (V_COUNT_CAND > 1) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, NULL, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'duplicate candidate rows for operation_id'
    );
    RETURN 'CANDIDATE_DUPLICATE';
  END IF;

  SELECT run_id, model_task, model_version, entity_key, prediction_at, horizon, input_cut,
         dataset_version, generated_at, instant_kind, axis_version, prediction_cohort,
         prediction_month, result_kind, result_num, result_label, score,
         status, use_status, input_hash, payload_hash
    INTO :V_RUN_ID, :V_MODEL_TASK, :V_MODEL_VERSION, :V_ENTITY_KEY, :V_PREDICTION_AT,
         :V_HORIZON, :V_INPUT_CUT, :V_DATASET_VERSION, :V_GENERATED_AT, :V_INSTANT_KIND,
         :V_AXIS_VERSION, :V_PREDICTION_COHORT, :V_PREDICTION_MONTH, :V_RESULT_KIND,
         :V_RESULT_NUM, :V_RESULT_LABEL, :V_SCORE, :V_STATUS, :V_USE_STATUS,
         :V_INPUT_HASH, :V_PAYLOAD_HASH
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
    WHERE operation_id = :P_OPERATION_ID;

  IF (V_INSTANT_KIND = 'ORDINAL_EXPERIMENTAL') THEN
    V_RECOMPUTED_HASH := EXAMEN_G9.DEV_I2.O2_CANONICAL_PAYLOAD_HASH_ORDINAL(
      :V_MODEL_TASK, :V_MODEL_VERSION, :V_ENTITY_KEY, :V_AXIS_VERSION,
      :V_PREDICTION_COHORT, :V_PREDICTION_MONTH, :V_HORIZON, :V_INPUT_CUT,
      :V_DATASET_VERSION, :V_RESULT_KIND, :V_RESULT_NUM, :V_RESULT_LABEL,
      :V_SCORE, :V_STATUS, :V_USE_STATUS, :V_INPUT_HASH
    );
  ELSE
    V_RECOMPUTED_HASH := EXAMEN_G9.DEV_I2.O2_CANONICAL_PAYLOAD_HASH(
      :V_MODEL_TASK, :V_MODEL_VERSION, :V_ENTITY_KEY, :V_PREDICTION_AT, :V_HORIZON,
      :V_INPUT_CUT, :V_DATASET_VERSION, :V_RESULT_KIND, :V_RESULT_NUM, :V_RESULT_LABEL,
      :V_SCORE, :V_STATUS, :V_USE_STATUS, :V_INPUT_HASH
    );
  END IF;

  IF (V_RECOMPUTED_HASH <> V_PAYLOAD_HASH) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, :V_RUN_ID, :V_MODEL_TASK, :V_ENTITY_KEY,
      :V_PAYLOAD_HASH, :V_RECOMPUTED_HASH, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'candidate payload_hash does not match canonical recomputation'
    );
    RETURN 'INTEGRITY_ERROR';
  END IF;

  IF (V_STATUS <> 'CANDIDATE' OR V_USE_STATUS <> 'EXPERIMENTAL') THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, :V_RUN_ID, :V_MODEL_TASK, :V_ENTITY_KEY,
      :V_PAYLOAD_HASH, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'candidate status/use_status incompatible with promotion'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  -- Separación de canales: CONTROL es exclusivo de X0 con fecha; EXPERIMENTAL_ORDINAL
  -- exige identidad ordinal. Así CONTROL y la ruta ordinal no se mezclan.
  IF (P_PUBLICATION_SCOPE = 'CONTROL'
      AND (V_INSTANT_KIND <> 'DATE_VERIFIED' OR V_DATASET_VERSION NOT LIKE 'X0-%')) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, :V_RUN_ID, :V_MODEL_TASK, :V_ENTITY_KEY,
      :V_PAYLOAD_HASH, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'CONTROL scope is reserved for X0 date-verified fixtures'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  IF (P_PUBLICATION_SCOPE = 'EXPERIMENTAL_ORDINAL'
      AND V_INSTANT_KIND <> 'ORDINAL_EXPERIMENTAL') THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, :V_RUN_ID, :V_MODEL_TASK, :V_ENTITY_KEY,
      :V_PAYLOAD_HASH, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'EXPERIMENTAL_ORDINAL requires instant_kind ORDINAL_EXPERIMENTAL'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  IF (P_PUBLICATION_SCOPE = 'EXPERIMENTAL_ORDINAL'
      AND V_AXIS_VERSION IS DISTINCT FROM EXAMEN_G9.DEV_I2.O2_CANONICAL_AXIS_VERSION()) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, :V_RUN_ID, :V_MODEL_TASK, :V_ENTITY_KEY,
      :V_PAYLOAD_HASH, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'EXPERIMENTAL_ORDINAL requires canonical axis_version ordinal-cohort-month/v1'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  IF (P_PUBLICATION_SCOPE = 'CONSUMER' AND V_INSTANT_KIND <> 'DATE_VERIFIED') THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, :V_RUN_ID, :V_MODEL_TASK, :V_ENTITY_KEY,
      :V_PAYLOAD_HASH, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'CONSUMER requires DATE_VERIFIED v0.1 publications'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  SELECT operation_id
    INTO :V_SUPERSEDES
    FROM (
      SELECT operation_id,
             ROW_NUMBER() OVER (
               ORDER BY published_at DESC, created_at DESC, publication_id DESC
             ) AS rn
      FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
      WHERE model_task = :V_MODEL_TASK
        AND model_version = :V_MODEL_VERSION
        AND entity_key = :V_ENTITY_KEY
        AND publication_scope = :P_PUBLICATION_SCOPE
        AND instant_kind = :V_INSTANT_KIND
        AND (
          (:V_INSTANT_KIND = 'DATE_VERIFIED'
             AND prediction_at = :V_PREDICTION_AT AND horizon = :V_HORIZON)
          OR
          (:V_INSTANT_KIND = 'ORDINAL_EXPERIMENTAL'
             AND axis_version = :V_AXIS_VERSION
             AND prediction_cohort = :V_PREDICTION_COHORT
             AND prediction_month = :V_PREDICTION_MONTH
             AND horizon = :V_HORIZON)
        )
    )
    WHERE rn = 1;

  V_PUBLICATION_ID := UUID_STRING();
  V_PUBLISHED_AT := COALESCE(:P_PUBLISHED_AT, CURRENT_TIMESTAMP());
  V_CREATED_AT := CURRENT_TIMESTAMP();
  V_POINTER_UPDATED_AT := CURRENT_TIMESTAMP();

  -- Referencia anterior del alcance, para auditoría del cambio de puntero.
  SELECT publication_id, operation_id
    INTO :V_PREV_PUBLICATION_ID, :V_PREV_OPERATION_ID
    FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
    WHERE pointer_name = 'PREDICTIVE'
      AND pointer_scope = :P_PUBLICATION_SCOPE
      AND (:P_PUBLICATION_SCOPE <> 'EXPERIMENTAL_ORDINAL' OR model_task = :V_MODEL_TASK);

  BEGIN
    BEGIN TRANSACTION;

    INSERT INTO EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED (
      publication_id, publication_scope, supersedes_operation_id, run_id, operation_id,
      model_task, model_version, entity_key, prediction_at, horizon, input_cut,
      dataset_version, generated_at, instant_kind, axis_version, prediction_cohort,
      prediction_month, result_kind, result_num, result_label, score,
      status, use_status, input_hash, payload_hash, published_at, created_at
    )
    SELECT
      :V_PUBLICATION_ID, :P_PUBLICATION_SCOPE, :V_SUPERSEDES, run_id, operation_id,
      model_task, model_version, entity_key, prediction_at, horizon, input_cut,
      dataset_version, generated_at, instant_kind, axis_version, prediction_cohort,
      prediction_month, result_kind, result_num, result_label, score,
      'PUBLISHED', :V_PUB_USE_STATUS, input_hash, payload_hash, :V_PUBLISHED_AT, :V_CREATED_AT
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
    WHERE operation_id = :P_OPERATION_ID;

    IF (P_SIMULATE_FAILURE) THEN
      RAISE V_SIMULATED_FAILURE;
    END IF;

    UPDATE EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
    SET pointer_state = 'GOVERNED_PUBLICATION',
        pointer_scope = :P_PUBLICATION_SCOPE,
        publication_scope = :P_PUBLICATION_SCOPE,
        operation_id = :P_OPERATION_ID,
        publication_id = :V_PUBLICATION_ID,
        model_task = :V_MODEL_TASK,
        model_version = :V_MODEL_VERSION,
        input_cut = :V_INPUT_CUT,
        dataset_version = :V_DATASET_VERSION,
        publication_status = 'PUBLISHED',
        use_status = :V_PUB_USE_STATUS,
        published_at = :V_PUBLISHED_AT,
        updated_at = :V_POINTER_UPDATED_AT,
        lock_version = lock_version + 1
    WHERE pointer_name = 'PREDICTIVE'
      AND pointer_scope = :P_PUBLICATION_SCOPE
      AND (:P_PUBLICATION_SCOPE <> 'EXPERIMENTAL_ORDINAL' OR model_task = :V_MODEL_TASK);

    IF (SQLROWCOUNT = 0) THEN
      INSERT INTO EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER (
        pointer_name, pointer_scope, pointer_state, publication_scope, operation_id,
        publication_id, model_task, model_version, input_cut, dataset_version,
        publication_status, use_status, published_at, updated_at, lock_version
      ) VALUES (
        'PREDICTIVE', :P_PUBLICATION_SCOPE, 'GOVERNED_PUBLICATION',
        :P_PUBLICATION_SCOPE, :P_OPERATION_ID, :V_PUBLICATION_ID, :V_MODEL_TASK,
        :V_MODEL_VERSION, :V_INPUT_CUT, :V_DATASET_VERSION, 'PUBLISHED',
        :V_PUB_USE_STATUS, :V_PUBLISHED_AT, :V_POINTER_UPDATED_AT, 1
      );
    END IF;

    -- Auditoría del cambio de puntero: actor/rol, alcance, publicación/operación
    -- anterior y nueva. No es una restauración (is_restoration=FALSE).
    V_AUDIT_ID := UUID_STRING();
    V_AUDIT_AT := CURRENT_TIMESTAMP();
    V_AUDIT_ACTOR := CURRENT_USER();
    V_AUDIT_ROLE := CURRENT_ROLE();
    INSERT INTO EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT (
      audit_id, occurred_at, actor, actor_role, operation_id, run_id, model_task, entity_key,
      payload_hash, existing_payload_hash, outcome, target_stage, detail,
      pointer_scope, previous_publication_id, new_publication_id, previous_operation_id,
      is_restoration, restore_motive
    ) VALUES (
      :V_AUDIT_ID, :V_AUDIT_AT, :V_AUDIT_ACTOR, :V_AUDIT_ROLE,
      :P_OPERATION_ID, :V_RUN_ID, :V_MODEL_TASK, :V_ENTITY_KEY,
      :V_PAYLOAD_HASH, NULL, 'PUBLISHED',
      'POINTER:' || :P_PUBLICATION_SCOPE,
      'candidate promoted to ' || :P_PUBLICATION_SCOPE || ' / ' || :V_PUB_USE_STATUS,
      :P_PUBLICATION_SCOPE, :V_PREV_PUBLICATION_ID, :V_PUBLICATION_ID,
      :V_PREV_OPERATION_ID, FALSE, NULL
    );

    COMMIT;
  EXCEPTION
    WHEN OTHER THEN
      ROLLBACK;
      CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
        :P_OPERATION_ID, :V_RUN_ID, :V_MODEL_TASK, :V_ENTITY_KEY,
        :V_PAYLOAD_HASH, NULL, 'PUBLISH_ROLLED_BACK', 'PUBLISHED',
        'transaction rolled back; publication and pointer were not applied'
      );
      RAISE;
  END;

  RETURN 'PUBLISHED';
END;
$$;

-- Publicación multi-entidad: publica TODOS los candidatos de un mismo `run_id` bajo un
-- único `publication_id`. Así la vista del alcance devuelve simultáneamente todas las
-- entidades de la publicación (no solo la última). Valida que el lote sea homogéneo en
-- tarea/version/corte/dataset/instant_kind/horizonte e identidad ordinal.
CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I2.O2_PUBLISH_PUBLICATION(
  P_RUN_ID            VARCHAR,
  P_PUBLICATION_SCOPE VARCHAR,
  P_PUBLISHED_AT      TIMESTAMP_NTZ,
  P_USE_STATUS        VARCHAR   DEFAULT NULL,
  P_SIMULATE_FAILURE  BOOLEAN   DEFAULT FALSE
)
RETURNS VARCHAR
LANGUAGE SQL
AS $$
DECLARE
  V_PUBLICATION_ID    VARCHAR;
  V_COUNT_PUB         NUMBER DEFAULT 0;
  V_COUNT_CAND        NUMBER DEFAULT 0;
  V_DISTINCT_META     NUMBER DEFAULT 0;
  V_INVALID_CAND      NUMBER DEFAULT 0;
  V_BAD_PAYLOAD_HASH  NUMBER DEFAULT 0;
  V_MODEL_TASK        VARCHAR;
  V_MODEL_VERSION     VARCHAR;
  V_INPUT_CUT         VARCHAR;
  V_DATASET_VERSION   VARCHAR;
  V_INSTANT_KIND      VARCHAR;
  V_HORIZON           VARCHAR;
  V_AXIS_VERSION      VARCHAR;
  V_PREDICTION_COHORT NUMBER;
  V_PREDICTION_MONTH  NUMBER;
  V_REP_OP            VARCHAR;
  V_PUBLISHED_AT      TIMESTAMP_NTZ;
  V_CREATED_AT        TIMESTAMP_NTZ;
  V_POINTER_UPDATED_AT TIMESTAMP_NTZ;
  V_PUB_USE_STATUS    VARCHAR;
  V_PREV_PUBLICATION_ID VARCHAR;
  V_PREV_OPERATION_ID   VARCHAR;
  V_AUDIT_OP          VARCHAR;
  V_SIMULATED_FAILURE EXCEPTION (-20001, 'simulated failure between publication insert and pointer update');
BEGIN
  V_AUDIT_OP := 'BATCH-' || COALESCE(:P_RUN_ID, 'UNRESOLVED');
  IF (P_RUN_ID IS NULL OR P_PUBLICATION_SCOPE IS NULL
      OR P_PUBLICATION_SCOPE NOT IN ('CONSUMER', 'CONTROL', 'EXPERIMENTAL_ORDINAL')) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :V_AUDIT_OP, :P_RUN_ID, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'invalid publication request'
    );
    RETURN 'INVALID_REQUEST';
  END IF;

  IF (P_USE_STATUS IS NULL) THEN
    IF (P_PUBLICATION_SCOPE = 'CONSUMER') THEN
      V_PUB_USE_STATUS := 'OPERATIVE';
    ELSE
      V_PUB_USE_STATUS := 'EXPERIMENTAL';
    END IF;
  ELSE
    V_PUB_USE_STATUS := P_USE_STATUS;
  END IF;

  IF (V_PUB_USE_STATUS NOT IN ('OPERATIVE', 'EXPERIMENTAL')) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :V_AUDIT_OP, :P_RUN_ID, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'use_status must be OPERATIVE or EXPERIMENTAL'
    );
    RETURN 'INVALID_REQUEST';
  END IF;

  IF (P_PUBLICATION_SCOPE <> 'CONSUMER' AND V_PUB_USE_STATUS <> 'EXPERIMENTAL') THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :V_AUDIT_OP, :P_RUN_ID, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'control/experimental publications must use EXPERIMENTAL'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  IF (P_PUBLICATION_SCOPE = 'CONSUMER' AND V_PUB_USE_STATUS <> 'OPERATIVE') THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :V_AUDIT_OP, :P_RUN_ID, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'consumer publications must use OPERATIVE'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  SELECT COUNT(*)
    INTO :V_COUNT_PUB
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
    WHERE run_id = :P_RUN_ID
      AND publication_scope = :P_PUBLICATION_SCOPE;

  IF (V_COUNT_PUB > 0) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :V_AUDIT_OP, :P_RUN_ID, NULL, NULL, NULL, NULL, 'PUBLISH_NOOP', 'PUBLISHED',
      'publication already exists for this run_id/scope; no write'
    );
    RETURN 'IDEMPOTENT_NOOP';
  END IF;

  SELECT COUNT(*)
    INTO :V_COUNT_CAND
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
    WHERE run_id = :P_RUN_ID;

  IF (V_COUNT_CAND = 0) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :V_AUDIT_OP, :P_RUN_ID, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'candidate not found for run_id'
    );
    RETURN 'CANDIDATE_NOT_FOUND';
  END IF;

  SELECT COUNT(*)
    INTO :V_INVALID_CAND
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
    WHERE run_id = :P_RUN_ID
      AND (status <> 'CANDIDATE' OR use_status <> 'EXPERIMENTAL');

  IF (V_INVALID_CAND > 0) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :V_AUDIT_OP, :P_RUN_ID, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'run_id contains candidates not in CANDIDATE/EXPERIMENTAL'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  SELECT COUNT(DISTINCT
           model_task || '|' || model_version || '|' || input_cut || '|' ||
           dataset_version || '|' || instant_kind || '|' || horizon || '|' ||
           COALESCE(axis_version, '<NULL>') || '|' ||
           COALESCE(TO_VARCHAR(prediction_cohort), '<NULL>') || '|' ||
           COALESCE(TO_VARCHAR(prediction_month), '<NULL>'))
    INTO :V_DISTINCT_META
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
    WHERE run_id = :P_RUN_ID;

  IF (V_DISTINCT_META <> 1) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :V_AUDIT_OP, :P_RUN_ID, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'run_id contains heterogeneous publication metadata'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  SELECT MIN(model_task), MIN(model_version), MIN(input_cut), MIN(dataset_version),
         MIN(instant_kind), MIN(horizon), MIN(axis_version),
         MIN(prediction_cohort), MIN(prediction_month), MIN(operation_id)
    INTO :V_MODEL_TASK, :V_MODEL_VERSION, :V_INPUT_CUT, :V_DATASET_VERSION,
         :V_INSTANT_KIND, :V_HORIZON, :V_AXIS_VERSION, :V_PREDICTION_COHORT,
         :V_PREDICTION_MONTH, :V_REP_OP
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
    WHERE run_id = :P_RUN_ID;

  V_AUDIT_OP := COALESCE(:V_REP_OP, :V_AUDIT_OP);

  IF (P_PUBLICATION_SCOPE = 'CONTROL'
      AND (V_INSTANT_KIND <> 'DATE_VERIFIED' OR V_DATASET_VERSION NOT LIKE 'X0-%')) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :V_REP_OP, :P_RUN_ID, :V_MODEL_TASK, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'CONTROL scope is reserved for X0 date-verified fixtures'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  IF (P_PUBLICATION_SCOPE = 'EXPERIMENTAL_ORDINAL'
      AND V_INSTANT_KIND <> 'ORDINAL_EXPERIMENTAL') THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :V_REP_OP, :P_RUN_ID, :V_MODEL_TASK, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'EXPERIMENTAL_ORDINAL requires instant_kind ORDINAL_EXPERIMENTAL'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  IF (P_PUBLICATION_SCOPE = 'EXPERIMENTAL_ORDINAL'
      AND V_AXIS_VERSION IS DISTINCT FROM EXAMEN_G9.DEV_I2.O2_CANONICAL_AXIS_VERSION()) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :V_REP_OP, :P_RUN_ID, :V_MODEL_TASK, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'EXPERIMENTAL_ORDINAL requires canonical axis_version ordinal-cohort-month/v1'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  IF (P_PUBLICATION_SCOPE = 'CONSUMER' AND V_INSTANT_KIND <> 'DATE_VERIFIED') THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :V_REP_OP, :P_RUN_ID, :V_MODEL_TASK, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'CONSUMER requires DATE_VERIFIED v0.1 publications'
    );
    RETURN 'VALIDATION_BLOCKED';
  END IF;

  -- R4/T1 · guarda previa a la promoción. La huella canónica del candidato se
  -- generó con status 'CANDIDATE' y use_status 'EXPERIMENTAL'; el lote se
  -- recompone con la misma semántica antes de insertar la publicación o mover
  -- el puntero. Un hash nulo o discrepante bloquea el conjunto completo.
  -- La ruta DATE_VERIFIED v0.1 conserva su contrato y no se reescribe aquí.
  IF (V_INSTANT_KIND = 'ORDINAL_EXPERIMENTAL') THEN
    SELECT COUNT(*)
      INTO :V_BAD_PAYLOAD_HASH
      FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE c
     WHERE c.run_id = :P_RUN_ID
       AND (
         c.payload_hash IS NULL
         OR EXAMEN_G9.DEV_I2.O2_CANONICAL_PAYLOAD_HASH_ORDINAL(
              c.model_task, c.model_version, c.entity_key, c.axis_version,
              c.prediction_cohort, c.prediction_month, c.horizon, c.input_cut,
              c.dataset_version, c.result_kind, c.result_num, c.result_label,
              c.score, 'CANDIDATE', 'EXPERIMENTAL', c.input_hash
            ) IS NULL
         OR c.payload_hash IS DISTINCT FROM EXAMEN_G9.DEV_I2.O2_CANONICAL_PAYLOAD_HASH_ORDINAL(
              c.model_task, c.model_version, c.entity_key, c.axis_version,
              c.prediction_cohort, c.prediction_month, c.horizon, c.input_cut,
              c.dataset_version, c.result_kind, c.result_num, c.result_label,
              c.score, 'CANDIDATE', 'EXPERIMENTAL', c.input_hash
            )
       );

    IF (V_BAD_PAYLOAD_HASH > 0) THEN
      CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
        :V_REP_OP, :P_RUN_ID, :V_MODEL_TASK, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
        'payload_hash recomposition mismatch or null; publication and pointer untouched'
      );
      RETURN 'VALIDATION_BLOCKED';
    END IF;
  END IF;

  V_PUBLICATION_ID := UUID_STRING();
  V_PUBLISHED_AT := COALESCE(:P_PUBLISHED_AT, CURRENT_TIMESTAMP());
  V_CREATED_AT := CURRENT_TIMESTAMP();
  V_POINTER_UPDATED_AT := CURRENT_TIMESTAMP();

  SELECT publication_id, operation_id
    INTO :V_PREV_PUBLICATION_ID, :V_PREV_OPERATION_ID
    FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
    WHERE pointer_name = 'PREDICTIVE'
      AND pointer_scope = :P_PUBLICATION_SCOPE
      AND (:P_PUBLICATION_SCOPE <> 'EXPERIMENTAL_ORDINAL' OR model_task = :V_MODEL_TASK);

  BEGIN
    BEGIN TRANSACTION;

    INSERT INTO EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED (
      publication_id, publication_scope, supersedes_operation_id, run_id, operation_id,
      model_task, model_version, entity_key, prediction_at, horizon, input_cut,
      dataset_version, generated_at, instant_kind, axis_version, prediction_cohort,
      prediction_month, result_kind, result_num, result_label, score,
      status, use_status, input_hash, payload_hash, published_at, created_at
    )
    SELECT
      :V_PUBLICATION_ID, :P_PUBLICATION_SCOPE, p.prev_operation_id,
      c.run_id, c.operation_id, c.model_task, c.model_version, c.entity_key,
      c.prediction_at, c.horizon, c.input_cut, c.dataset_version, c.generated_at,
      c.instant_kind, c.axis_version, c.prediction_cohort, c.prediction_month,
      c.result_kind, c.result_num, c.result_label, c.score,
      'PUBLISHED', :V_PUB_USE_STATUS, c.input_hash, c.payload_hash,
      :V_PUBLISHED_AT, :V_CREATED_AT
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE c
    LEFT JOIN (
      SELECT publication_scope, model_task, model_version, entity_key, instant_kind,
             prediction_at, axis_version, prediction_cohort, prediction_month, horizon,
             operation_id AS prev_operation_id
      FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
      QUALIFY ROW_NUMBER() OVER (
        PARTITION BY publication_scope, model_task, model_version, entity_key, instant_kind,
                     prediction_at, axis_version, prediction_cohort, prediction_month, horizon
        ORDER BY published_at DESC, created_at DESC, publication_id DESC
      ) = 1
    ) p
      ON p.publication_scope = :P_PUBLICATION_SCOPE
     AND p.model_task = c.model_task
     AND p.model_version = c.model_version
     AND p.entity_key = c.entity_key
     AND p.instant_kind = c.instant_kind
     AND p.prediction_at IS NOT DISTINCT FROM c.prediction_at
     AND p.axis_version IS NOT DISTINCT FROM c.axis_version
     AND p.prediction_cohort IS NOT DISTINCT FROM c.prediction_cohort
     AND p.prediction_month IS NOT DISTINCT FROM c.prediction_month
     AND p.horizon = c.horizon
    WHERE c.run_id = :P_RUN_ID;

    IF (P_SIMULATE_FAILURE) THEN
      RAISE V_SIMULATED_FAILURE;
    END IF;

    UPDATE EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
    SET pointer_state = 'GOVERNED_PUBLICATION',
        pointer_scope = :P_PUBLICATION_SCOPE,
        publication_scope = :P_PUBLICATION_SCOPE,
        operation_id = :V_REP_OP,
        publication_id = :V_PUBLICATION_ID,
        model_task = :V_MODEL_TASK,
        model_version = :V_MODEL_VERSION,
        input_cut = :V_INPUT_CUT,
        dataset_version = :V_DATASET_VERSION,
        publication_status = 'PUBLISHED',
        use_status = :V_PUB_USE_STATUS,
        published_at = :V_PUBLISHED_AT,
        updated_at = :V_POINTER_UPDATED_AT,
        lock_version = lock_version + 1
    WHERE pointer_name = 'PREDICTIVE'
      AND pointer_scope = :P_PUBLICATION_SCOPE
      AND (:P_PUBLICATION_SCOPE <> 'EXPERIMENTAL_ORDINAL' OR model_task = :V_MODEL_TASK);

    IF (SQLROWCOUNT = 0) THEN
      INSERT INTO EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER (
        pointer_name, pointer_scope, pointer_state, publication_scope, operation_id,
        publication_id, model_task, model_version, input_cut, dataset_version,
        publication_status, use_status, published_at, updated_at, lock_version
      ) VALUES (
        'PREDICTIVE', :P_PUBLICATION_SCOPE, 'GOVERNED_PUBLICATION',
        :P_PUBLICATION_SCOPE, :V_REP_OP, :V_PUBLICATION_ID, :V_MODEL_TASK,
        :V_MODEL_VERSION, :V_INPUT_CUT, :V_DATASET_VERSION, 'PUBLISHED',
        :V_PUB_USE_STATUS, :V_PUBLISHED_AT, :V_POINTER_UPDATED_AT, 1
      );
    END IF;

    -- Auditoría por entidad: el lote queda trazado con su publication_id común.
    INSERT INTO EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT (
      audit_id, occurred_at, actor, actor_role, operation_id, run_id, model_task, entity_key,
      payload_hash, existing_payload_hash, outcome, target_stage, detail,
      pointer_scope, previous_publication_id, new_publication_id, previous_operation_id,
      is_restoration, restore_motive
    )
    SELECT UUID_STRING(), CURRENT_TIMESTAMP(), CURRENT_USER(), CURRENT_ROLE(),
           c.operation_id, c.run_id, c.model_task, c.entity_key,
           c.payload_hash, NULL, 'PUBLISHED', 'POINTER:' || :P_PUBLICATION_SCOPE,
           'candidate promoted in publication ' || :V_PUBLICATION_ID,
           :P_PUBLICATION_SCOPE, :V_PREV_PUBLICATION_ID, :V_PUBLICATION_ID,
           :V_PREV_OPERATION_ID, FALSE, NULL
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE c
    WHERE c.run_id = :P_RUN_ID;

    COMMIT;
  EXCEPTION
    WHEN OTHER THEN
      ROLLBACK;
      CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
        :V_REP_OP, :P_RUN_ID, :V_MODEL_TASK, NULL,
        NULL, NULL, 'PUBLISH_ROLLED_BACK', 'PUBLISHED',
        'transaction rolled back; multi-entity publication and pointer were not applied'
      );
      RAISE;
  END;

  RETURN 'PUBLISHED';
END;
$$;

-- Auditoría específica de restauración de puntero. Guarda actor/rol (vía CURRENT_USER/
-- CURRENT_ROLE), alcance, publication_id y operation_id anterior/nuevo, marca de
-- restauración y motivo. La tabla O2_OPERATION_AUDIT ya contiene actor/actor_role.
CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I2.O2_WRITE_RESTORE_AUDIT(
  P_OPERATION_ID            VARCHAR,
  P_PREVIOUS_OPERATION_ID   VARCHAR,
  P_RUN_ID                  VARCHAR,
  P_MODEL_TASK              VARCHAR,
  P_ENTITY_KEY              VARCHAR,
  P_POINTER_SCOPE           VARCHAR,
  P_PREVIOUS_PUBLICATION_ID VARCHAR,
  P_NEW_PUBLICATION_ID      VARCHAR,
  P_OUTCOME                 VARCHAR,
  P_RESTORE_MOTIVE          VARCHAR,
  P_DETAIL                  VARCHAR
)
RETURNS VARCHAR
LANGUAGE SQL
AS $$
DECLARE
  V_AUDIT_ID VARCHAR;
  V_NOW      TIMESTAMP_NTZ;
  V_ACTOR    VARCHAR;
  V_ROLE     VARCHAR;
BEGIN
  V_AUDIT_ID := UUID_STRING();
  V_NOW := CURRENT_TIMESTAMP();
  V_ACTOR := CURRENT_USER();
  V_ROLE := CURRENT_ROLE();
  INSERT INTO EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT (
    audit_id, occurred_at, actor, actor_role, operation_id, run_id, model_task, entity_key,
    payload_hash, existing_payload_hash, outcome, target_stage, detail,
    pointer_scope, previous_publication_id, new_publication_id, previous_operation_id,
    is_restoration, restore_motive
  ) VALUES (
    :V_AUDIT_ID, :V_NOW, :V_ACTOR, :V_ROLE,
    COALESCE(:P_OPERATION_ID, 'RESTORE-UNRESOLVED'), :P_RUN_ID, :P_MODEL_TASK, :P_ENTITY_KEY,
    NULL, NULL, :P_OUTCOME,
    'POINTER:' || COALESCE(:P_POINTER_SCOPE, 'UNKNOWN'), :P_DETAIL,
    :P_POINTER_SCOPE, :P_PREVIOUS_PUBLICATION_ID, :P_NEW_PUBLICATION_ID,
    :P_PREVIOUS_OPERATION_ID, TRUE, :P_RESTORE_MOTIVE
  );
  RETURN :V_AUDIT_ID;
END;
$$;

-- Restauración gobernada del puntero predictivo a una publicación ya existente.
-- - Valida alcance, motivo y existencia exacta de la publicación objetivo dentro del
--   mismo alcance (CONSUMER, CONTROL o EXPERIMENTAL_ORDINAL).
-- - Acepta publicaciones multi-entidad: cuenta publication_id distintos, no filas.
-- - Exige una única fila de puntero por alcance (en EXPERIMENTAL_ORDINAL, una por
--   model_task, para que M1 y M2 coexistan) y un estado gobernado
--   (GOVERNED_EMPTY/GOVERNED_PUBLICATION); cualquier otro estado, ambigüedad o
--   incompatibilidad se rechaza sin mover el puntero (fail-closed).
-- - La fila publicada nunca se muta: solo se mueve la referencia del puntero.
CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I2.O2_RESTORE_PUBLICATION(
  P_PUBLICATION_SCOPE    VARCHAR,
  P_TARGET_PUBLICATION_ID VARCHAR,
  P_TARGET_OPERATION_ID  VARCHAR DEFAULT NULL,
  P_RESTORE_MOTIVE       VARCHAR DEFAULT NULL
)
RETURNS VARCHAR
LANGUAGE SQL
AS $$
DECLARE
  V_TARGET_COUNT        NUMBER DEFAULT 0;
  V_TARGET_OP           VARCHAR;
  V_TARGET_RUN          VARCHAR;
  V_TARGET_TASK         VARCHAR;
  V_TARGET_VERSION      VARCHAR;
  V_TARGET_ENTITY       VARCHAR;
  V_TARGET_CUT          VARCHAR;
  V_TARGET_DS           VARCHAR;
  V_TARGET_USE          VARCHAR;
  V_TARGET_STATUS       VARCHAR;
  V_TARGET_PUB_AT       TIMESTAMP_NTZ;
  V_TARGET_USE_EXPECTED VARCHAR;
  V_PTR_COUNT           NUMBER DEFAULT 0;
  V_PTR_STATE           VARCHAR;
  V_PTR_PUB             VARCHAR;
  V_PTR_OP              VARCHAR;
  V_AUDIT_OP            VARCHAR;
BEGIN
  IF (P_PUBLICATION_SCOPE IS NULL
      OR P_PUBLICATION_SCOPE NOT IN ('CONSUMER', 'CONTROL', 'EXPERIMENTAL_ORDINAL')
      OR P_TARGET_PUBLICATION_ID IS NULL
      OR TRIM(COALESCE(P_RESTORE_MOTIVE, '')) = '') THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_RESTORE_AUDIT(
      COALESCE(:P_TARGET_OPERATION_ID, 'RESTORE-UNRESOLVED'), NULL, NULL, NULL, NULL,
      :P_PUBLICATION_SCOPE, NULL, :P_TARGET_PUBLICATION_ID, 'RESTORE_BLOCKED',
      :P_RESTORE_MOTIVE, 'missing scope/target/motive'
    );
    RETURN 'RESTORE_BLOCKED';
  END IF;

  -- Resuelve primero la publicación objetivo (y su model_task): en EXPERIMENTAL_ORDINAL
  -- M1 y M2 coexisten como filas de puntero distintas, y la restauración debe mover
  -- solo la fila de la tarea objetivo sin desplazar a la otra.
  -- Cuenta publication_id distintos para admitir publicaciones multi-entidad.
  SELECT COUNT(DISTINCT publication_id)
    INTO :V_TARGET_COUNT
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
    WHERE publication_id = :P_TARGET_PUBLICATION_ID
      AND publication_scope = :P_PUBLICATION_SCOPE
      AND (:P_TARGET_OPERATION_ID IS NULL OR operation_id = :P_TARGET_OPERATION_ID);

  IF (V_TARGET_COUNT <> 1) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_RESTORE_AUDIT(
      COALESCE(:P_TARGET_OPERATION_ID, 'RESTORE-UNRESOLVED'), NULL, NULL, NULL, NULL,
      :P_PUBLICATION_SCOPE, NULL, :P_TARGET_PUBLICATION_ID, 'RESTORE_BLOCKED',
      :P_RESTORE_MOTIVE, 'target publication not found or ambiguous in scope'
    );
    RETURN 'RESTORE_BLOCKED';
  END IF;

  SELECT MIN(operation_id), MIN(run_id), MIN(model_task), MIN(model_version),
         MIN(input_cut), MIN(dataset_version), MIN(use_status), MIN(status),
         MAX(published_at)
    INTO :V_TARGET_OP, :V_TARGET_RUN, :V_TARGET_TASK, :V_TARGET_VERSION,
         :V_TARGET_CUT, :V_TARGET_DS, :V_TARGET_USE, :V_TARGET_STATUS, :V_TARGET_PUB_AT
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
    WHERE publication_id = :P_TARGET_PUBLICATION_ID
      AND publication_scope = :P_PUBLICATION_SCOPE
      AND (:P_TARGET_OPERATION_ID IS NULL OR operation_id = :P_TARGET_OPERATION_ID);

  -- Una fila de puntero por alcance; en EXPERIMENTAL_ORDINAL, una por model_task.
  SELECT COUNT(*)
    INTO :V_PTR_COUNT
    FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
    WHERE pointer_name = 'PREDICTIVE'
      AND pointer_scope = :P_PUBLICATION_SCOPE
      AND (:P_PUBLICATION_SCOPE <> 'EXPERIMENTAL_ORDINAL' OR model_task = :V_TARGET_TASK);

  IF (V_PTR_COUNT <> 1) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_RESTORE_AUDIT(
      COALESCE(:P_TARGET_OPERATION_ID, 'RESTORE-UNRESOLVED'), NULL, :V_TARGET_RUN, :V_TARGET_TASK, NULL,
      :P_PUBLICATION_SCOPE, NULL, :P_TARGET_PUBLICATION_ID, 'RESTORE_BLOCKED',
      :P_RESTORE_MOTIVE, 'pointer rows for scope/model_task <> 1'
    );
    RETURN 'RESTORE_BLOCKED';
  END IF;

  SELECT pointer_state, publication_id, operation_id
    INTO :V_PTR_STATE, :V_PTR_PUB, :V_PTR_OP
    FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
    WHERE pointer_name = 'PREDICTIVE'
      AND pointer_scope = :P_PUBLICATION_SCOPE
      AND (:P_PUBLICATION_SCOPE <> 'EXPERIMENTAL_ORDINAL' OR model_task = :V_TARGET_TASK);

  IF (V_PTR_STATE IS NULL
      OR V_PTR_STATE NOT IN ('GOVERNED_EMPTY', 'GOVERNED_PUBLICATION')) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_RESTORE_AUDIT(
      COALESCE(:P_TARGET_OPERATION_ID, 'RESTORE-UNRESOLVED'), :V_PTR_OP, :V_TARGET_RUN, :V_TARGET_TASK, NULL,
      :P_PUBLICATION_SCOPE, :V_PTR_PUB, :P_TARGET_PUBLICATION_ID, 'RESTORE_BLOCKED',
      :P_RESTORE_MOTIVE, 'pointer state is not governed'
    );
    RETURN 'RESTORE_BLOCKED';
  END IF;

  IF (P_PUBLICATION_SCOPE = 'CONSUMER') THEN
    V_TARGET_USE_EXPECTED := 'OPERATIVE';
  ELSE
    V_TARGET_USE_EXPECTED := 'EXPERIMENTAL';
  END IF;

  V_AUDIT_OP := COALESCE(:V_TARGET_OP, :P_TARGET_OPERATION_ID, 'RESTORE-UNRESOLVED');

  IF (V_TARGET_STATUS IS NULL OR V_TARGET_STATUS <> 'PUBLISHED'
      OR V_TARGET_USE IS NULL OR V_TARGET_USE <> V_TARGET_USE_EXPECTED) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_RESTORE_AUDIT(
      :V_AUDIT_OP, :V_PTR_OP, :V_TARGET_RUN, :V_TARGET_TASK, NULL,
      :P_PUBLICATION_SCOPE, :V_PTR_PUB, :P_TARGET_PUBLICATION_ID, 'RESTORE_BLOCKED',
      :P_RESTORE_MOTIVE, 'target publication status/use_status incompatible with scope'
    );
    RETURN 'RESTORE_BLOCKED';
  END IF;

  IF (V_PTR_STATE = 'GOVERNED_PUBLICATION'
      AND V_PTR_PUB = :P_TARGET_PUBLICATION_ID
      AND V_PTR_OP = :V_TARGET_OP) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_RESTORE_AUDIT(
      :V_AUDIT_OP, :V_PTR_OP, :V_TARGET_RUN, :V_TARGET_TASK, NULL,
      :P_PUBLICATION_SCOPE, :V_PTR_PUB, :P_TARGET_PUBLICATION_ID, 'RESTORE_NOOP',
      :P_RESTORE_MOTIVE, 'pointer already at target publication; no write'
    );
    RETURN 'IDEMPOTENT_NOOP';
  END IF;

  BEGIN
    BEGIN TRANSACTION;

    UPDATE EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
    SET pointer_state = 'GOVERNED_PUBLICATION',
        publication_scope = :P_PUBLICATION_SCOPE,
        operation_id = :V_TARGET_OP,
        publication_id = :P_TARGET_PUBLICATION_ID,
        model_task = :V_TARGET_TASK,
        model_version = :V_TARGET_VERSION,
        input_cut = :V_TARGET_CUT,
        dataset_version = :V_TARGET_DS,
        publication_status = 'PUBLISHED',
        use_status = :V_TARGET_USE,
        published_at = :V_TARGET_PUB_AT,
        updated_at = CURRENT_TIMESTAMP(),
        lock_version = lock_version + 1
    WHERE pointer_name = 'PREDICTIVE'
      AND pointer_scope = :P_PUBLICATION_SCOPE
      AND (:P_PUBLICATION_SCOPE <> 'EXPERIMENTAL_ORDINAL' OR model_task = :V_TARGET_TASK);

    IF (SQLROWCOUNT = 0) THEN
      ROLLBACK;
      CALL EXAMEN_G9.DEV_I2.O2_WRITE_RESTORE_AUDIT(
        :V_AUDIT_OP, :V_PTR_OP, :V_TARGET_RUN, :V_TARGET_TASK, NULL,
        :P_PUBLICATION_SCOPE, :V_PTR_PUB, :P_TARGET_PUBLICATION_ID, 'RESTORE_BLOCKED',
        :P_RESTORE_MOTIVE, 'pointer update affected zero rows'
      );
      RETURN 'RESTORE_BLOCKED';
    END IF;

    CALL EXAMEN_G9.DEV_I2.O2_WRITE_RESTORE_AUDIT(
      :V_AUDIT_OP, :V_PTR_OP, :V_TARGET_RUN, :V_TARGET_TASK, NULL,
      :P_PUBLICATION_SCOPE, :V_PTR_PUB, :P_TARGET_PUBLICATION_ID, 'RESTORED',
      :P_RESTORE_MOTIVE, 'pointer restored to governed publication'
    );

    COMMIT;
  EXCEPTION
    WHEN OTHER THEN
      ROLLBACK;
      CALL EXAMEN_G9.DEV_I2.O2_WRITE_RESTORE_AUDIT(
        :V_AUDIT_OP, :V_PTR_OP, :V_TARGET_RUN, :V_TARGET_TASK, NULL,
        :P_PUBLICATION_SCOPE, :V_PTR_PUB, :P_TARGET_PUBLICATION_ID, 'RESTORE_BLOCKED',
        :P_RESTORE_MOTIVE, 'restore transaction rolled back'
      );
      RETURN 'RESTORE_BLOCKED';
  END;

  RETURN 'RESTORED';
END;
$$;
