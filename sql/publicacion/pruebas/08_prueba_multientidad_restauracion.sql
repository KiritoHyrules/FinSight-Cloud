-- Prueba 8 · aislamiento multi-entidad y restauración gobernada/auditada.
-- Verifica que entidades y alcances distintos (CONSUMER vs CONTROL) no se mezclen ni
-- filtren datos al publicar o restaurar, y que O2_RESTORE_PUBLICATION:
--   a) resuelve exactamente la publicación apuntada (no la más reciente),
--   b) registra actor/rol, alcance, publication_id/operation_id anterior y nuevo,
--      marca is_restoration y motivo,
--   c) rechaza de forma fail-closed estados inválidos/no gobernados sin mover el puntero.
-- Datos exclusivamente sintéticos (ME-TEST); limpia solo sus propias operaciones.

SET ME_PREDICTION_AT = TO_TIMESTAMP_NTZ('2026-03-01T00:00:00');
SET ME_GENERATED_AT = CURRENT_TIMESTAMP();
SET ME_MODEL_VERSION = 'me-v1';
SET ME_DS = 'ME-DS-20261207';
SET ME_DT_C_A = TO_TIMESTAMP_NTZ('2026-03-01T00:00:01');
SET ME_DT_C_B = TO_TIMESTAMP_NTZ('2026-03-01T00:00:02');
SET ME_DT_K_A = TO_TIMESTAMP_NTZ('2026-03-01T00:00:03');
SET ME_DT_K_B = TO_TIMESTAMP_NTZ('2026-03-01T00:00:04');
SET ME_NULL_LABEL = NULL::VARCHAR;
SET ME_NULL_SCORE = NULL::FLOAT;

SET ME_HASH_C_A = (SELECT SHA2('ME-TEST|M1|me-v1|ME-C-A|2026-03-01T00:00:00Z|P1M|ME-C-A-C1|ME-DS-20261207', 256));
SET ME_HASH_C_B = (SELECT SHA2('ME-TEST|M1|me-v1|ME-C-B|2026-03-01T00:00:00Z|P1M|ME-C-B-C1|ME-DS-20261207', 256));
SET ME_HASH_K_A = (SELECT SHA2('ME-TEST|M1|me-v1|ME-K-A|2026-03-01T00:00:00Z|P1M|ME-K-A-C1|ME-DS-20261207', 256));
SET ME_HASH_K_B = (SELECT SHA2('ME-TEST|M2|me-v1|ME-K-B|2026-03-01T00:00:00Z|P1M|ME-K-B-C1|ME-DS-20261207', 256));

SET ME_OP_C_A = (SELECT EXAMEN_G9.DEV_I2.O2_DERIVE_OPERATION_ID(
  'M1', $ME_MODEL_VERSION, $ME_DS, 'ME-C-A-C1', $ME_PREDICTION_AT, 'P1M', $ME_HASH_C_A));
SET ME_OP_C_B = (SELECT EXAMEN_G9.DEV_I2.O2_DERIVE_OPERATION_ID(
  'M1', $ME_MODEL_VERSION, $ME_DS, 'ME-C-B-C1', $ME_PREDICTION_AT, 'P1M', $ME_HASH_C_B));
SET ME_OP_K_A = (SELECT EXAMEN_G9.DEV_I2.O2_DERIVE_OPERATION_ID(
  'M1', $ME_MODEL_VERSION, $ME_DS, 'ME-K-A-C1', $ME_PREDICTION_AT, 'P1M', $ME_HASH_K_A));
SET ME_OP_K_B = (SELECT EXAMEN_G9.DEV_I2.O2_DERIVE_OPERATION_ID(
  'M2', $ME_MODEL_VERSION, $ME_DS, 'ME-K-B-C1', $ME_PREDICTION_AT, 'P1M', $ME_HASH_K_B));

-- Limpieza idempotente de corridas previas de esta prueba.
UPDATE EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
SET pointer_state = 'GOVERNED_EMPTY',
    publication_scope = NULL,
    operation_id = NULL,
    publication_id = NULL,
    model_task = NULL,
    model_version = NULL,
    input_cut = NULL,
    dataset_version = NULL,
    publication_status = NULL,
    use_status = NULL,
    published_at = NULL,
    updated_at = CURRENT_TIMESTAMP(),
    lock_version = 0
WHERE pointer_name = 'PREDICTIVE'
  AND pointer_scope IN ('CONSUMER', 'CONTROL')
  AND operation_id IN ($ME_OP_C_A, $ME_OP_C_B, $ME_OP_K_A, $ME_OP_K_B);

DELETE FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
WHERE operation_id IN ($ME_OP_C_A, $ME_OP_C_B, $ME_OP_K_A, $ME_OP_K_B)
   OR (is_restoration = TRUE AND restore_motive LIKE 'ME-TEST%');
DELETE FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
WHERE operation_id IN ($ME_OP_C_A, $ME_OP_C_B, $ME_OP_K_A, $ME_OP_K_B);
DELETE FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
WHERE operation_id IN ($ME_OP_C_A, $ME_OP_C_B, $ME_OP_K_A, $ME_OP_K_B);
DELETE FROM EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY
WHERE operation_id IN ($ME_OP_C_A, $ME_OP_C_B, $ME_OP_K_A, $ME_OP_K_B);

-- Registro de candidatos: dos entidades CONSUMER y dos entidades CONTROL.
CALL EXAMEN_G9.DEV_I2.O2_REGISTER_CANDIDATE(
  'RUN-ME-C-A-20261207', $ME_OP_C_A, 'M1', $ME_MODEL_VERSION, 'ME-C-A',
  $ME_PREDICTION_AT, 'P1M', 'ME-C-A-C1', $ME_DS, $ME_GENERATED_AT,
  'QUANTITATIVE', 10.1::FLOAT, $ME_NULL_LABEL, $ME_NULL_SCORE,
  'CANDIDATE', 'EXPERIMENTAL', $ME_HASH_C_A
);
CALL EXAMEN_G9.DEV_I2.O2_REGISTER_CANDIDATE(
  'RUN-ME-C-B-20261207', $ME_OP_C_B, 'M1', $ME_MODEL_VERSION, 'ME-C-B',
  $ME_PREDICTION_AT, 'P1M', 'ME-C-B-C1', $ME_DS, $ME_GENERATED_AT,
  'QUANTITATIVE', 20.2::FLOAT, $ME_NULL_LABEL, $ME_NULL_SCORE,
  'CANDIDATE', 'EXPERIMENTAL', $ME_HASH_C_B
);
CALL EXAMEN_G9.DEV_I2.O2_REGISTER_CANDIDATE(
  'RUN-ME-K-A-20261207', $ME_OP_K_A, 'M1', $ME_MODEL_VERSION, 'ME-K-A',
  $ME_PREDICTION_AT, 'P1M', 'ME-K-A-C1', $ME_DS, $ME_GENERATED_AT,
  'QUANTITATIVE', 30.3::FLOAT, $ME_NULL_LABEL, $ME_NULL_SCORE,
  'CANDIDATE', 'EXPERIMENTAL', $ME_HASH_K_A
);
CALL EXAMEN_G9.DEV_I2.O2_REGISTER_CANDIDATE(
  'RUN-ME-K-B-20261207', $ME_OP_K_B, 'M2', $ME_MODEL_VERSION, 'ME-K-B',
  $ME_PREDICTION_AT, 'P1M', 'ME-K-B-C1', $ME_DS, $ME_GENERATED_AT,
  'CLASS', NULL::FLOAT, 'HIGH'::VARCHAR, 0.91::FLOAT,
  'CANDIDATE', 'EXPERIMENTAL', $ME_HASH_K_B
);

-- Publica dos entidades CONSUMER; el puntero queda en la segunda (C-B).
CALL EXAMEN_G9.DEV_I2.O2_PUBLISH_CANDIDATE(
  $ME_OP_C_A, 'CONSUMER', $ME_DT_C_A, 'OPERATIVE', FALSE
);
CALL EXAMEN_G9.DEV_I2.O2_PUBLISH_CANDIDATE(
  $ME_OP_C_B, 'CONSUMER', $ME_DT_C_B, 'OPERATIVE', FALSE
);

SET ME_PUB_C_A = (
  SELECT MAX(publication_id) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  WHERE operation_id = $ME_OP_C_A AND publication_scope = 'CONSUMER'
);
SET ME_PUB_C_B = (
  SELECT MAX(publication_id) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  WHERE operation_id = $ME_OP_C_B AND publication_scope = 'CONSUMER'
);

SELECT
  'TEST_8_CONSUMER_ENTITIES' AS TEST_ID,
  (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS POINTER_OP,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE dataset_version = $ME_DS) AS VIEW_ROWS_DATASET,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_C_A) AS C_A_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_C_B) AS C_B_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
     WHERE dataset_version = $ME_DS) AS CONTROL_VIEW_ROWS,
  IFF((SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
         WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') = $ME_OP_C_B
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
             WHERE dataset_version = $ME_DS) = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
             WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_C_A) = 0
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
             WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_C_B) = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
             WHERE dataset_version = $ME_DS) = 0,
      'PASS', 'FAIL') AS CONSUMER_ENTITY_ISOLATION_CHECK;

-- Restauración CONSUMER de C-B a C-A: solo C-A debe quedar visible.
CALL EXAMEN_G9.DEV_I2.O2_RESTORE_PUBLICATION(
  'CONSUMER', $ME_PUB_C_A, $ME_OP_C_A, 'ME-TEST restore consumer C-B -> C-A'
);

SELECT
  'TEST_8_RESTORE_CONSUMER' AS TEST_ID,
  (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS POINTER_OP,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE dataset_version = $ME_DS) AS VIEW_ROWS_DATASET,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_C_A) AS C_A_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_C_B) AS C_B_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id = $ME_OP_C_A AND outcome = 'RESTORED'
       AND pointer_scope = 'CONSUMER' AND is_restoration = TRUE) AS RESTORE_AUDIT_ROWS,
  (SELECT MAX(previous_publication_id) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id = $ME_OP_C_A AND outcome = 'RESTORED') AS PREVIOUS_PUBLICATION_ID,
  (SELECT MAX(new_publication_id) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id = $ME_OP_C_A AND outcome = 'RESTORED') AS NEW_PUBLICATION_ID,
  (SELECT MAX(previous_operation_id) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id = $ME_OP_C_A AND outcome = 'RESTORED') AS PREVIOUS_OPERATION_ID,
  IFF((SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
         WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') = $ME_OP_C_A
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
             WHERE dataset_version = $ME_DS) = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
             WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_C_A) = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
             WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_C_B) = 0,
      'PASS', 'FAIL') AS RESTORE_CONSUMER_CHECK,
  IFF((SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
        WHERE operation_id = $ME_OP_C_A AND outcome = 'RESTORED'
          AND pointer_scope = 'CONSUMER' AND is_restoration = TRUE
          AND previous_publication_id = $ME_PUB_C_B
          AND new_publication_id = $ME_PUB_C_A
          AND previous_operation_id = $ME_OP_C_B) = 1,
      'PASS', 'FAIL') AS RESTORE_AUDIT_CHECK;

-- Publica dos entidades CONTROL; no debe mover el puntero CONSUMER ni la vista operativa.
SET ME_CONSUMER_OP_BEFORE = (
  SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
  WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER'
);
SET ME_CONSUMER_VERSION_BEFORE = (
  SELECT lock_version FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
  WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER'
);

CALL EXAMEN_G9.DEV_I2.O2_PUBLISH_CANDIDATE(
  $ME_OP_K_A, 'CONTROL', $ME_DT_K_A, 'EXPERIMENTAL', FALSE
);
CALL EXAMEN_G9.DEV_I2.O2_PUBLISH_CANDIDATE(
  $ME_OP_K_B, 'CONTROL', $ME_DT_K_B, 'EXPERIMENTAL', FALSE
);

SET ME_PUB_K_A = (
  SELECT MAX(publication_id) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  WHERE operation_id = $ME_OP_K_A AND publication_scope = 'CONTROL'
);
SET ME_PUB_K_B = (
  SELECT MAX(publication_id) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  WHERE operation_id = $ME_OP_K_B AND publication_scope = 'CONTROL'
);

SELECT
  'TEST_8_CONTROL_ENTITIES' AS TEST_ID,
  (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONTROL') AS CONTROL_POINTER_OP,
  (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS CONSUMER_POINTER_OP,
  (SELECT lock_version FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS CONSUMER_VERSION,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
     WHERE dataset_version = $ME_DS) AS CONTROL_VIEW_ROWS_DATASET,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
     WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_K_A) AS K_A_CONTROL_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
     WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_K_B) AS K_B_CONTROL_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE dataset_version = $ME_DS) AS OPERATIVE_ROWS_DATASET,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE dataset_version = $ME_DS AND entity_key IN ('ME-K-A', 'ME-K-B')) AS CONTROL_LEAK_TO_OPERATIVE,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_EXPERIMENTAL_PUBLISHED
     WHERE dataset_version = $ME_DS) AS EXPERIMENTAL_CATALOG_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_EXPERIMENTAL_PUBLISHED
     WHERE dataset_version NOT LIKE 'X0-%' AND model_task = 'M2'
       AND entity_key = 'ME-K-B') AS EXPERIMENTAL_M2_ROWS,
  IFF((SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
         WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') = $ME_CONSUMER_OP_BEFORE
      AND (SELECT lock_version FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
             WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') = $ME_CONSUMER_VERSION_BEFORE
      AND (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
             WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONTROL') = $ME_OP_K_B
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
             WHERE dataset_version = $ME_DS) = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
             WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_K_A) = 0
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
             WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_K_B) = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
             WHERE dataset_version = $ME_DS) = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
             WHERE dataset_version = $ME_DS AND entity_key IN ('ME-K-A', 'ME-K-B')) = 0
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_EXPERIMENTAL_PUBLISHED
             WHERE dataset_version = $ME_DS) = 2,
      'PASS', 'FAIL') AS CONTROL_ENTITY_ISOLATION_CHECK;

-- Restauración CONTROL de K-B a K-A sin alterar el puntero CONSUMER.
CALL EXAMEN_G9.DEV_I2.O2_RESTORE_PUBLICATION(
  'CONTROL', $ME_PUB_K_A, $ME_OP_K_A, 'ME-TEST restore control K-B -> K-A'
);

SELECT
  'TEST_8_RESTORE_CONTROL' AS TEST_ID,
  (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONTROL') AS CONTROL_POINTER_OP,
  (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS CONSUMER_POINTER_OP,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
     WHERE dataset_version = $ME_DS) AS CONTROL_VIEW_ROWS_DATASET,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
     WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_K_A) AS K_A_CONTROL_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
     WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_K_B) AS K_B_CONTROL_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_C_A) AS CONSUMER_ROWS_STILL_VISIBLE,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id = $ME_OP_K_A AND outcome = 'RESTORED'
       AND pointer_scope = 'CONTROL' AND is_restoration = TRUE) AS RESTORE_AUDIT_ROWS,
  (SELECT MAX(previous_publication_id) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id = $ME_OP_K_A AND outcome = 'RESTORED') AS PREVIOUS_PUBLICATION_ID,
  (SELECT MAX(new_publication_id) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id = $ME_OP_K_A AND outcome = 'RESTORED') AS NEW_PUBLICATION_ID,
  IFF((SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
         WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONTROL') = $ME_OP_K_A
      AND (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
             WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') = $ME_CONSUMER_OP_BEFORE
      AND (SELECT lock_version FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
             WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') = $ME_CONSUMER_VERSION_BEFORE
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
             WHERE dataset_version = $ME_DS) = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
             WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_K_A) = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
             WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_K_B) = 0
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
             WHERE dataset_version = $ME_DS AND operation_id = $ME_OP_C_A) = 1,
      'PASS', 'FAIL') AS RESTORE_CONTROL_CHECK,
  IFF((SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
        WHERE operation_id = $ME_OP_K_A AND outcome = 'RESTORED'
          AND pointer_scope = 'CONTROL' AND is_restoration = TRUE
          AND previous_publication_id = $ME_PUB_K_B
          AND new_publication_id = $ME_PUB_K_A
          AND previous_operation_id = $ME_OP_K_B) = 1,
      'PASS', 'FAIL') AS RESTORE_AUDIT_CHECK;

-- Fail-closed: objetivo de otro alcance, motivo vacío, objetivo inexistente y
-- estado de puntero no gobernado. En todos los casos el puntero CONSUMER no cambia.
CALL EXAMEN_G9.DEV_I2.O2_RESTORE_PUBLICATION(
  'CONSUMER', $ME_PUB_K_A, $ME_OP_K_A, 'ME-TEST cross-scope should fail'
);
CALL EXAMEN_G9.DEV_I2.O2_RESTORE_PUBLICATION(
  'CONSUMER', $ME_PUB_C_B, $ME_OP_C_B, '   '
);
CALL EXAMEN_G9.DEV_I2.O2_RESTORE_PUBLICATION(
  'CONSUMER', '00000000-0000-0000-0000-000000000000', NULL, 'ME-TEST missing publication'
);

UPDATE EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
SET pointer_state = 'UNGOVERNED_TMP'
WHERE pointer_name = 'PREDICTIVE'
  AND pointer_scope = 'CONSUMER';

CALL EXAMEN_G9.DEV_I2.O2_RESTORE_PUBLICATION(
  'CONSUMER', $ME_PUB_C_B, $ME_OP_C_B, 'ME-TEST ungoverned state should fail'
);

SELECT
  'TEST_8_FAIL_CLOSED' AS TEST_ID,
  (SELECT pointer_state FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS CONSUMER_STATE,
  (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS CONSUMER_POINTER_OP,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE is_restoration = TRUE AND outcome = 'RESTORE_BLOCKED'
       AND (operation_id IN ($ME_OP_C_A, $ME_OP_C_B, $ME_OP_K_A, $ME_OP_K_B)
            OR restore_motive LIKE 'ME-TEST%')) AS BLOCKED_AUDIT_ROWS,
  IFF((SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
        WHERE is_restoration = TRUE AND outcome = 'RESTORE_BLOCKED'
          AND (operation_id IN ($ME_OP_C_A, $ME_OP_C_B, $ME_OP_K_A, $ME_OP_K_B)
               OR restore_motive LIKE 'ME-TEST%')) >= 4, 'PASS', 'FAIL') AS BLOCKED_AUDIT_CHECK,
  IFF((SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
        WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') = $ME_OP_C_A,
      'PASS', 'FAIL') AS POINTER_UNCHANGED_CHECK;

-- Recupera el estado gobernado y limpia exclusivamente los datos sintéticos ME-TEST.
UPDATE EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
SET pointer_state = 'GOVERNED_EMPTY',
    publication_scope = NULL,
    operation_id = NULL,
    publication_id = NULL,
    model_task = NULL,
    model_version = NULL,
    input_cut = NULL,
    dataset_version = NULL,
    publication_status = NULL,
    use_status = NULL,
    published_at = NULL,
    updated_at = CURRENT_TIMESTAMP(),
    lock_version = 0
WHERE pointer_name = 'PREDICTIVE'
  AND pointer_scope IN ('CONSUMER', 'CONTROL')
  AND operation_id IN ($ME_OP_C_A, $ME_OP_C_B, $ME_OP_K_A, $ME_OP_K_B);

DELETE FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
WHERE operation_id IN ($ME_OP_C_A, $ME_OP_C_B, $ME_OP_K_A, $ME_OP_K_B)
   OR (is_restoration = TRUE AND restore_motive LIKE 'ME-TEST%');
DELETE FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
WHERE operation_id IN ($ME_OP_C_A, $ME_OP_C_B, $ME_OP_K_A, $ME_OP_K_B);
DELETE FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
WHERE operation_id IN ($ME_OP_C_A, $ME_OP_C_B, $ME_OP_K_A, $ME_OP_K_B);
DELETE FROM EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY
WHERE operation_id IN ($ME_OP_C_A, $ME_OP_C_B, $ME_OP_K_A, $ME_OP_K_B);

SELECT
  'TEST_8_FINAL_STATE' AS TEST_ID,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
     WHERE dataset_version = $ME_DS) AS ME_PUBLISHED_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
     WHERE dataset_version = $ME_DS) AS ME_CANDIDATE_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE) AS OPERATIVE_ROWS_TOTAL,
  (SELECT pointer_state FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS CONSUMER_STATE,
  (SELECT pointer_state FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONTROL') AS CONTROL_STATE;
