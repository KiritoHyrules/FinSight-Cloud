-- Prueba 7 · atomicidad de publicación y regresión de los hallazgos de I3.
-- 7A: falla controlada entre el INSERT de publicación y el UPDATE del puntero.
--     Debe revertir todo (sin fila publicada, puntero intacto) y el reintento debe
--     aplicar PUBLISHED, no IDEMPOTENT_NOOP.
-- 7B: dos versiones de una clave CONSUMER; la vista debe exponer 1 sola fila vigente
--     con status='PUBLISHED' y use_status='OPERATIVE'.
-- 7C: ejecuta el reset de control X0 y verifica que el puntero CONSUMER y su
--     lock_version (versión) permanecen intactos.
-- 7D: regresión de restauración del puntero: V1 -> V2 -> V1. Tras restaurar el
--     puntero CONSUMER a V1, la vista debe devolver exclusivamente V1 (0 filas de V2).
--
-- Datos exclusivamente sintéticos. Limpia solo sus propias operaciones I3.
-- La prueba 7C invoca O2_RESET_CONTROL_X0(), definido por 00_reset_control_x0.sql.

SET I3_PREDICTION_AT = TO_TIMESTAMP_NTZ('2026-02-01T00:00:00');
SET I3_GENERATED_AT = CURRENT_TIMESTAMP();
SET I3_PUBLISHED_AT_V1 = TO_TIMESTAMP_NTZ('2026-02-01T00:00:01');
SET I3_PUBLISHED_AT_V2 = TO_TIMESTAMP_NTZ('2026-02-01T00:00:02');
SET I3_NULL_LABEL = NULL::VARCHAR;
SET I3_NULL_SCORE = NULL::FLOAT;
SET I3_V1_RESULT_NUM = 1.5::FLOAT;
SET I3_V2_RESULT_NUM = 3.5::FLOAT;
SET I3_V1_INPUT_HASH = (
  SELECT SHA2('I3-REG|M1|demo-v1|I3-REG-001|2026-02-01T00:00:00Z|P1M|I3-C1|I3-DS-20261206', 256)
);
SET I3_V2_INPUT_HASH = (
  SELECT SHA2('I3-REG|M1|demo-v1|I3-REG-001|2026-02-01T00:00:00Z|P1M|I3-C2|I3-DS-20261206', 256)
);
SET I3_V1_OP = (
  SELECT EXAMEN_G9.DEV_I2.O2_DERIVE_OPERATION_ID(
    'M1', 'demo-v1', 'I3-DS-20261206', 'I3-C1', $I3_PREDICTION_AT, 'P1M', $I3_V1_INPUT_HASH
  )
);
SET I3_V2_OP = (
  SELECT EXAMEN_G9.DEV_I2.O2_DERIVE_OPERATION_ID(
    'M1', 'demo-v1', 'I3-DS-20261206', 'I3-C2', $I3_PREDICTION_AT, 'P1M', $I3_V2_INPUT_HASH
  )
);
-- 7D · clave CONSUMER independiente para probar la restauración del puntero (V1 -> V2 -> V1).
SET I3_D1_INPUT_HASH = (
  SELECT SHA2('I3-REG7D|M1|demo-v1|I3-REG-7D|2026-02-01T00:00:00Z|P1M|I3-D1|I3-DS-20261206', 256)
);
SET I3_D2_INPUT_HASH = (
  SELECT SHA2('I3-REG7D|M1|demo-v1|I3-REG-7D|2026-02-01T00:00:00Z|P1M|I3-D2|I3-DS-20261206', 256)
);
SET I3_D1_OP = (
  SELECT EXAMEN_G9.DEV_I2.O2_DERIVE_OPERATION_ID(
    'M1', 'demo-v1', 'I3-DS-20261206', 'I3-D1', $I3_PREDICTION_AT, 'P1M', $I3_D1_INPUT_HASH
  )
);
SET I3_D2_OP = (
  SELECT EXAMEN_G9.DEV_I2.O2_DERIVE_OPERATION_ID(
    'M1', 'demo-v1', 'I3-DS-20261206', 'I3-D2', $I3_PREDICTION_AT, 'P1M', $I3_D2_INPUT_HASH
  )
);

-- Limpieza idempotente de las operaciones de esta prueba (no toca otros alcances).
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
  AND pointer_scope = 'CONSUMER'
  AND operation_id IN ($I3_V1_OP, $I3_V2_OP, $I3_D1_OP, $I3_D2_OP);

DELETE FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
WHERE operation_id IN ($I3_V1_OP, $I3_V2_OP, $I3_D1_OP, $I3_D2_OP);
DELETE FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
WHERE operation_id IN ($I3_V1_OP, $I3_V2_OP, $I3_D1_OP, $I3_D2_OP);
DELETE FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
WHERE operation_id IN ($I3_V1_OP, $I3_V2_OP, $I3_D1_OP, $I3_D2_OP);
DELETE FROM EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY
WHERE operation_id IN ($I3_V1_OP, $I3_V2_OP, $I3_D1_OP, $I3_D2_OP);

-- Helper de prueba: llama a la publicación con falla controlada y captura el error.
CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I2.O2_TEST_PUBLISH_EXPECT_FAILURE(
  P_OPERATION_ID      VARCHAR,
  P_PUBLICATION_SCOPE VARCHAR,
  P_PUBLISHED_AT      TIMESTAMP_NTZ,
  P_USE_STATUS        VARCHAR
)
RETURNS VARCHAR
LANGUAGE SQL
AS $$
DECLARE
  V_RESULT VARCHAR DEFAULT 'NOT_RUN';
BEGIN
  BEGIN
    CALL EXAMEN_G9.DEV_I2.O2_PUBLISH_CANDIDATE(
      :P_OPERATION_ID, :P_PUBLICATION_SCOPE, :P_PUBLISHED_AT, :P_USE_STATUS, TRUE
    );
    V_RESULT := 'UNEXPECTED_SUCCESS';
  EXCEPTION
    WHEN OTHER THEN
      V_RESULT := 'EXPECTED_FAILURE';
  END;
  RETURN V_RESULT;
END;
$$;

CALL EXAMEN_G9.DEV_I2.O2_REGISTER_CANDIDATE(
  'RUN-I3-REG-V1-20261206', $I3_V1_OP, 'M1', 'demo-v1', 'I3-REG-001',
  $I3_PREDICTION_AT, 'P1M', 'I3-C1', 'I3-DS-20261206', $I3_GENERATED_AT,
  'QUANTITATIVE', $I3_V1_RESULT_NUM, $I3_NULL_LABEL, $I3_NULL_SCORE,
  'CANDIDATE', 'EXPERIMENTAL', $I3_V1_INPUT_HASH
);

CALL EXAMEN_G9.DEV_I2.O2_REGISTER_CANDIDATE(
  'RUN-I3-REG-V2-20261206', $I3_V2_OP, 'M1', 'demo-v1', 'I3-REG-001',
  $I3_PREDICTION_AT, 'P1M', 'I3-C2', 'I3-DS-20261206', $I3_GENERATED_AT,
  'QUANTITATIVE', $I3_V2_RESULT_NUM, $I3_NULL_LABEL, $I3_NULL_SCORE,
  'CANDIDATE', 'EXPERIMENTAL', $I3_V2_INPUT_HASH
);

-- 7A · falla controlada después del INSERT y antes del UPDATE del puntero.
SET I3_CONSUMER_STATE_BEFORE = (
  SELECT pointer_state FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
  WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER'
);
SET I3_CONSUMER_OP_BEFORE = (
  SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
  WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER'
);
SET I3_CONSUMER_VERSION_BEFORE = (
  SELECT lock_version FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
  WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER'
);

CALL EXAMEN_G9.DEV_I2.O2_TEST_PUBLISH_EXPECT_FAILURE(
  $I3_V1_OP, 'CONSUMER', $I3_PUBLISHED_AT_V1, 'OPERATIVE'
);

SELECT
  'TEST_7A_AFTER_FAILURE' AS TEST_ID,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
     WHERE operation_id = $I3_V1_OP) AS PUBLISHED_ROWS,
  IFF((SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
       WHERE operation_id = $I3_V1_OP) = 0, 'PASS', 'FAIL') AS PUBLISHED_ROLLED_BACK_CHECK,
  (SELECT pointer_state FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS POINTER_STATE_AFTER,
  IFF((SELECT pointer_state FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
       WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER')
      IS NOT DISTINCT FROM $I3_CONSUMER_STATE_BEFORE, 'PASS', 'FAIL') AS POINTER_STATE_CHECK,
  IFF((SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
       WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER')
      IS NOT DISTINCT FROM $I3_CONSUMER_OP_BEFORE, 'PASS', 'FAIL') AS POINTER_OP_CHECK,
  IFF((SELECT lock_version FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
       WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER')
      IS NOT DISTINCT FROM $I3_CONSUMER_VERSION_BEFORE, 'PASS', 'FAIL') AS POINTER_VERSION_CHECK,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id = $I3_V1_OP AND outcome = 'PUBLISH_ROLLED_BACK') AS ROLLBACK_AUDIT_ROWS,
  IFF((SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
       WHERE operation_id = $I3_V1_OP AND outcome = 'PUBLISH_ROLLED_BACK') >= 1, 'PASS', 'FAIL') AS ROLLBACK_AUDIT_CHECK;

-- 7A · reintento: debe publicar de verdad (no IDEMPOTENT_NOOP).
CALL EXAMEN_G9.DEV_I2.O2_PUBLISH_CANDIDATE(
  $I3_V1_OP, 'CONSUMER', $I3_PUBLISHED_AT_V1, 'OPERATIVE', FALSE
);

SELECT
  'TEST_7A_RETRY' AS TEST_ID,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
     WHERE operation_id = $I3_V1_OP) AS PUBLISHED_ROWS,
  IFF((SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
       WHERE operation_id = $I3_V1_OP) = 1, 'PASS', 'FAIL') AS RETRY_APPLIED_CHECK,
  (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS POINTER_OP_AFTER,
  IFF((SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
       WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') = $I3_V1_OP,
      'PASS', 'FAIL') AS POINTER_OP_CHECK,
  (SELECT lock_version FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS POINTER_VERSION_AFTER,
  IFF((SELECT lock_version FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
       WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER')
      = $I3_CONSUMER_VERSION_BEFORE + 1, 'PASS', 'FAIL') AS POINTER_VERSION_CHECK;

-- 7B · segunda versión de la misma clave CONSUMER.
CALL EXAMEN_G9.DEV_I2.O2_PUBLISH_CANDIDATE(
  $I3_V2_OP, 'CONSUMER', $I3_PUBLISHED_AT_V2, 'OPERATIVE', FALSE
);

SELECT
  'TEST_7B_TWO_VERSIONS' AS TEST_ID,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-001' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M' AND publication_scope = 'CONSUMER') AS PUBLISHED_VERSIONS,
  IFF((SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
       WHERE model_task = 'M1' AND model_version = 'demo-v1'
         AND entity_key = 'I3-REG-001' AND prediction_at = $I3_PREDICTION_AT
         AND horizon = 'P1M' AND publication_scope = 'CONSUMER') = 2, 'PASS', 'FAIL') AS TWO_VERSIONS_CHECK,
  (SELECT supersedes_operation_id FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
     WHERE operation_id = $I3_V2_OP) AS V2_SUPERSEDES,
  IFF((SELECT supersedes_operation_id FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
       WHERE operation_id = $I3_V2_OP) = $I3_V1_OP, 'PASS', 'FAIL') AS SUPERSEDES_CHECK,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-001' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M') AS VIEW_ROWS,
  IFF((SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
       WHERE model_task = 'M1' AND model_version = 'demo-v1'
         AND entity_key = 'I3-REG-001' AND prediction_at = $I3_PREDICTION_AT
         AND horizon = 'P1M') = 1, 'PASS', 'FAIL') AS VIEW_SINGLE_ROW_CHECK,
  (SELECT MAX(operation_id) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-001' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M') AS VIEW_OPERATION_ID,
  IFF((SELECT MAX(operation_id) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
       WHERE model_task = 'M1' AND model_version = 'demo-v1'
         AND entity_key = 'I3-REG-001' AND prediction_at = $I3_PREDICTION_AT
         AND horizon = 'P1M') = $I3_V2_OP, 'PASS', 'FAIL') AS VIEW_IS_CURRENT_CHECK,
  (SELECT MAX(status) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-001' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M') AS VIEW_STATUS,
  (SELECT MAX(use_status) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-001' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M') AS VIEW_USE_STATUS,
  IFF((SELECT MAX(use_status) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
       WHERE model_task = 'M1' AND model_version = 'demo-v1'
         AND entity_key = 'I3-REG-001' AND prediction_at = $I3_PREDICTION_AT
         AND horizon = 'P1M') = 'OPERATIVE', 'PASS', 'FAIL') AS VIEW_USE_STATUS_CHECK;

-- 7C · reset de control X0: el puntero CONSUMER y su versión no deben cambiar.
SET I3_CONSUMER_OP_BEFORE_RESET = (
  SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
  WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER'
);
SET I3_CONSUMER_PUB_BEFORE_RESET = (
  SELECT publication_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
  WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER'
);
SET I3_CONSUMER_VERSION_BEFORE_RESET = (
  SELECT lock_version FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
  WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER'
);

CALL EXAMEN_G9.DEV_I2.O2_RESET_CONTROL_X0();

SELECT
  'TEST_7C_AFTER_RESET' AS TEST_ID,
  $I3_CONSUMER_OP_BEFORE_RESET AS CONSUMER_OP_BEFORE,
  (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS CONSUMER_OP_AFTER,
  IFF((SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
       WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER')
      IS NOT DISTINCT FROM $I3_CONSUMER_OP_BEFORE_RESET, 'PASS', 'FAIL') AS CONSUMER_OP_CHECK,
  $I3_CONSUMER_PUB_BEFORE_RESET AS CONSUMER_PUB_BEFORE,
  (SELECT publication_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS CONSUMER_PUB_AFTER,
  IFF((SELECT publication_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
       WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER')
      IS NOT DISTINCT FROM $I3_CONSUMER_PUB_BEFORE_RESET, 'PASS', 'FAIL') AS CONSUMER_PUB_CHECK,
  $I3_CONSUMER_VERSION_BEFORE_RESET AS CONSUMER_VERSION_BEFORE,
  (SELECT lock_version FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS CONSUMER_VERSION_AFTER,
  IFF((SELECT lock_version FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
       WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER')
      IS NOT DISTINCT FROM $I3_CONSUMER_VERSION_BEFORE_RESET, 'PASS', 'FAIL') AS CONSUMER_VERSION_CHECK,
  (SELECT pointer_state FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONTROL') AS CONTROL_STATE_AFTER,
  IFF((SELECT pointer_state FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
       WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONTROL') = 'GOVERNED_EMPTY',
      'PASS', 'FAIL') AS CONTROL_RESET_CHECK,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-001' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M') AS VIEW_ROWS_AFTER_RESET,
  IFF((SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
       WHERE model_task = 'M1' AND model_version = 'demo-v1'
         AND entity_key = 'I3-REG-001' AND prediction_at = $I3_PREDICTION_AT
         AND horizon = 'P1M') = 1, 'PASS', 'FAIL') AS VIEW_AFTER_RESET_CHECK;

-- 7D · regresión de restauración del puntero (V1 -> V2 -> V1) en alcance CONSUMER.
-- La vista debe resolver la publicación exacta apuntada por el puntero, no la fecha.
-- a) publica V1 (clave independiente) y la vista devuelve V1.
-- b) publica V2 y la vista devuelve V2.
-- c) restaura el puntero CONSUMER a V1 y la vista devuelve exclusivamente V1 (0 filas de V2).
CALL EXAMEN_G9.DEV_I2.O2_REGISTER_CANDIDATE(
  'RUN-I3-REG7D-V1-20261206', $I3_D1_OP, 'M1', 'demo-v1', 'I3-REG-7D',
  $I3_PREDICTION_AT, 'P1M', 'I3-D1', 'I3-DS-20261206', $I3_GENERATED_AT,
  'QUANTITATIVE', $I3_V1_RESULT_NUM, $I3_NULL_LABEL, $I3_NULL_SCORE,
  'CANDIDATE', 'EXPERIMENTAL', $I3_D1_INPUT_HASH
);

CALL EXAMEN_G9.DEV_I2.O2_REGISTER_CANDIDATE(
  'RUN-I3-REG7D-V2-20261206', $I3_D2_OP, 'M1', 'demo-v1', 'I3-REG-7D',
  $I3_PREDICTION_AT, 'P1M', 'I3-D2', 'I3-DS-20261206', $I3_GENERATED_AT,
  'QUANTITATIVE', $I3_V2_RESULT_NUM, $I3_NULL_LABEL, $I3_NULL_SCORE,
  'CANDIDATE', 'EXPERIMENTAL', $I3_D2_INPUT_HASH
);

-- 7D.a · publica V1 y verifica que la vista devuelve V1.
CALL EXAMEN_G9.DEV_I2.O2_PUBLISH_CANDIDATE(
  $I3_D1_OP, 'CONSUMER', $I3_PUBLISHED_AT_V1, 'OPERATIVE', FALSE
);

SELECT
  'TEST_7D_A_V1' AS TEST_ID,
  (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS POINTER_OPERATION_ID,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M') AS VIEW_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M' AND operation_id = $I3_D1_OP) AS V1_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M' AND operation_id = $I3_D2_OP) AS V2_ROWS,
  IFF((SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
        WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') = $I3_D1_OP
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
            WHERE model_task = 'M1' AND model_version = 'demo-v1'
              AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
              AND horizon = 'P1M') = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
            WHERE model_task = 'M1' AND model_version = 'demo-v1'
              AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
              AND horizon = 'P1M' AND operation_id = $I3_D1_OP) = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
            WHERE model_task = 'M1' AND model_version = 'demo-v1'
              AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
              AND horizon = 'P1M' AND operation_id = $I3_D2_OP) = 0,
      'PASS', 'FAIL') AS V1_IS_VISIBLE_CHECK;

-- 7D.b · publica V2 y verifica que la vista devuelve V2.
CALL EXAMEN_G9.DEV_I2.O2_PUBLISH_CANDIDATE(
  $I3_D2_OP, 'CONSUMER', $I3_PUBLISHED_AT_V2, 'OPERATIVE', FALSE
);

SELECT
  'TEST_7D_B_V2' AS TEST_ID,
  (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS POINTER_OPERATION_ID,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M') AS VIEW_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M' AND operation_id = $I3_D1_OP) AS V1_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M' AND operation_id = $I3_D2_OP) AS V2_ROWS,
  IFF((SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
        WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') = $I3_D2_OP
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
            WHERE model_task = 'M1' AND model_version = 'demo-v1'
              AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
              AND horizon = 'P1M') = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
            WHERE model_task = 'M1' AND model_version = 'demo-v1'
              AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
              AND horizon = 'P1M' AND operation_id = $I3_D2_OP) = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
            WHERE model_task = 'M1' AND model_version = 'demo-v1'
              AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
              AND horizon = 'P1M' AND operation_id = $I3_D1_OP) = 0,
      'PASS', 'FAIL') AS V2_IS_VISIBLE_CHECK;

-- 7D.c · restaura el puntero CONSUMER a la publicación V1 mediante el procedimiento
-- gobernado O2_RESTORE_PUBLICATION (auditado y fail-closed) y verifica V1 exclusivo.
SET I3_D1_PUBLICATION_ID = (
  SELECT MAX(publication_id) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  WHERE operation_id = $I3_D1_OP AND publication_scope = 'CONSUMER'
);
SET I3_D2_PUBLICATION_ID = (
  SELECT MAX(publication_id) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  WHERE operation_id = $I3_D2_OP AND publication_scope = 'CONSUMER'
);

CALL EXAMEN_G9.DEV_I2.O2_RESTORE_PUBLICATION(
  'CONSUMER', $I3_D1_PUBLICATION_ID, $I3_D1_OP, 'I3-REG7D restore V2 -> V1'
);

SELECT
  'TEST_7D_C_RESTORED_V1' AS TEST_ID,
  (SELECT operation_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS POINTER_OPERATION_ID,
  (SELECT publication_id FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS POINTER_PUBLICATION_ID,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M') AS VIEW_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M' AND operation_id = $I3_D1_OP) AS V1_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
     WHERE model_task = 'M1' AND model_version = 'demo-v1'
       AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
       AND horizon = 'P1M' AND operation_id = $I3_D2_OP) AS V2_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id = $I3_D1_OP AND outcome = 'RESTORED'
       AND pointer_scope = 'CONSUMER' AND is_restoration = TRUE) AS RESTORE_AUDIT_ROWS,
  (SELECT MAX(previous_publication_id) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id = $I3_D1_OP AND outcome = 'RESTORED') AS RESTORE_PREVIOUS_PUBLICATION_ID,
  (SELECT MAX(new_publication_id) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id = $I3_D1_OP AND outcome = 'RESTORED') AS RESTORE_NEW_PUBLICATION_ID,
  (SELECT MAX(restore_motive) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id = $I3_D1_OP AND outcome = 'RESTORED') AS RESTORE_MOTIVE,
  IFF((SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
        WHERE model_task = 'M1' AND model_version = 'demo-v1'
          AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
          AND horizon = 'P1M') = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
            WHERE model_task = 'M1' AND model_version = 'demo-v1'
              AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
              AND horizon = 'P1M' AND operation_id = $I3_D1_OP) = 1
      AND (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_OPERATIVE
            WHERE model_task = 'M1' AND model_version = 'demo-v1'
              AND entity_key = 'I3-REG-7D' AND prediction_at = $I3_PREDICTION_AT
              AND horizon = 'P1M' AND operation_id = $I3_D2_OP) = 0,
      'PASS', 'FAIL') AS RESTORATION_TO_V1_CHECK,
  IFF((SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
        WHERE operation_id = $I3_D1_OP AND outcome = 'RESTORED'
          AND pointer_scope = 'CONSUMER' AND is_restoration = TRUE
          AND previous_publication_id = $I3_D2_PUBLICATION_ID
          AND new_publication_id = $I3_D1_PUBLICATION_ID) = 1,
      'PASS', 'FAIL') AS RESTORE_AUDIT_CHECK;

-- Limpieza final de los datos sintéticos de esta prueba (deja auditoría como evidencia).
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
  AND pointer_scope = 'CONSUMER'
  AND operation_id IN ($I3_V1_OP, $I3_V2_OP, $I3_D1_OP, $I3_D2_OP);

DELETE FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
WHERE operation_id IN ($I3_V1_OP, $I3_V2_OP, $I3_D1_OP, $I3_D2_OP);
DELETE FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
WHERE operation_id IN ($I3_V1_OP, $I3_V2_OP, $I3_D1_OP, $I3_D2_OP);
DELETE FROM EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY
WHERE operation_id IN ($I3_V1_OP, $I3_V2_OP, $I3_D1_OP, $I3_D2_OP);

DROP PROCEDURE IF EXISTS EXAMEN_G9.DEV_I2.O2_TEST_PUBLISH_EXPECT_FAILURE(VARCHAR, VARCHAR, TIMESTAMP_NTZ, VARCHAR);

SELECT
  'TEST_7_FINAL_STATE' AS TEST_ID,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
     WHERE operation_id IN ($I3_V1_OP, $I3_V2_OP, $I3_D1_OP, $I3_D2_OP)) AS I3_PUBLISHED_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
     WHERE operation_id IN ($I3_V1_OP, $I3_V2_OP, $I3_D1_OP, $I3_D2_OP)) AS I3_CANDIDATE_ROWS,
  (SELECT pointer_state FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS CONSUMER_STATE,
  (SELECT lock_version FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
     WHERE pointer_name = 'PREDICTIVE' AND pointer_scope = 'CONSUMER') AS CONSUMER_VERSION;
