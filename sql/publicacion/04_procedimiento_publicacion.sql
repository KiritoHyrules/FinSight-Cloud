-- O2 · publicación explícita desde candidato a publicado.
-- Historial inmutable: no se actualiza ninguna versión previa; la nueva fila referencia
-- la operación que reemplaza mediante supersedes_operation_id.
-- publication_scope='CONTROL' permite validar el cableado sin exponer fixtures a I3.
-- Contrato G1: status='PUBLISHED'; use_status IN ('OPERATIVE','EXPERIMENTAL').
-- La promoción se ejecuta en una transacción explícita: la fila publicada y el
-- puntero del alcance se confirman juntos o se revierten juntos.
-- El puntero del alcance (CONSUMER/CONTROL) registra el identificador exacto de la
-- publicación vigente en `publication_id` + `operation_id`, que es lo que consumen
-- las vistas (JOIN directo, no selección por fecha).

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
  V_SIMULATED_FAILURE EXCEPTION (-20001, 'simulated failure between publication insert and pointer update');
BEGIN
  IF (P_OPERATION_ID IS NULL OR P_PUBLICATION_SCOPE IS NULL
      OR P_PUBLICATION_SCOPE NOT IN ('CONSUMER', 'CONTROL')) THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, NULL, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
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
      :P_OPERATION_ID, NULL, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'use_status must be OPERATIVE or EXPERIMENTAL'
    );
    RETURN 'INVALID_REQUEST';
  END IF;

  IF (P_PUBLICATION_SCOPE = 'CONTROL' AND V_PUB_USE_STATUS <> 'EXPERIMENTAL') THEN
    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, NULL, NULL, NULL, NULL, NULL, 'PUBLISH_BLOCKED', 'PUBLISHED',
      'control publications must use EXPERIMENTAL'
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
         dataset_version, generated_at, result_kind, result_num, result_label, score,
         status, use_status, input_hash, payload_hash
    INTO :V_RUN_ID, :V_MODEL_TASK, :V_MODEL_VERSION, :V_ENTITY_KEY, :V_PREDICTION_AT,
         :V_HORIZON, :V_INPUT_CUT, :V_DATASET_VERSION, :V_GENERATED_AT, :V_RESULT_KIND,
         :V_RESULT_NUM, :V_RESULT_LABEL, :V_SCORE, :V_STATUS, :V_USE_STATUS,
         :V_INPUT_HASH, :V_PAYLOAD_HASH
    FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
    WHERE operation_id = :P_OPERATION_ID;

  V_RECOMPUTED_HASH := EXAMEN_G9.DEV_I2.O2_CANONICAL_PAYLOAD_HASH(
    :V_MODEL_TASK, :V_MODEL_VERSION, :V_ENTITY_KEY, :V_PREDICTION_AT, :V_HORIZON,
    :V_INPUT_CUT, :V_DATASET_VERSION, :V_RESULT_KIND, :V_RESULT_NUM, :V_RESULT_LABEL,
    :V_SCORE, :V_STATUS, :V_USE_STATUS, :V_INPUT_HASH
  );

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
        AND prediction_at = :V_PREDICTION_AT
        AND horizon = :V_HORIZON
        AND publication_scope = :P_PUBLICATION_SCOPE
    )
    WHERE rn = 1;

  V_PUBLICATION_ID := UUID_STRING();
  V_PUBLISHED_AT := COALESCE(:P_PUBLISHED_AT, CURRENT_TIMESTAMP());
  V_CREATED_AT := CURRENT_TIMESTAMP();
  V_POINTER_UPDATED_AT := CURRENT_TIMESTAMP();

  BEGIN
    BEGIN TRANSACTION;

    INSERT INTO EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED (
      publication_id, publication_scope, supersedes_operation_id, run_id, operation_id,
      model_task, model_version, entity_key, prediction_at, horizon, input_cut,
      dataset_version, generated_at, result_kind, result_num, result_label, score,
      status, use_status, input_hash, payload_hash, published_at, created_at
    )
    SELECT
      :V_PUBLICATION_ID, :P_PUBLICATION_SCOPE, :V_SUPERSEDES, run_id, operation_id,
      model_task, model_version, entity_key, prediction_at, horizon, input_cut,
      dataset_version, generated_at, result_kind, result_num, result_label, score,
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
      AND pointer_scope = :P_PUBLICATION_SCOPE;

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

    CALL EXAMEN_G9.DEV_I2.O2_WRITE_AUDIT(
      :P_OPERATION_ID, :V_RUN_ID, :V_MODEL_TASK, :V_ENTITY_KEY,
      :V_PAYLOAD_HASH, NULL, 'PUBLISHED', 'PUBLISHED',
      'candidate promoted to ' || :P_PUBLICATION_SCOPE || ' / ' || :V_PUB_USE_STATUS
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
