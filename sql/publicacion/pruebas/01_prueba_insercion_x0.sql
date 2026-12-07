-- Prueba 1 · inserción de X0 (M1) como candidato CANDIDATE/EXPERIMENTAL.
-- Esperado: APPLIED, 1 fila candidata, 1 operación en registro, 1 APPLIED en auditoría.

SET (X0_OPERATION_ID, X0_MODEL_TASK, X0_MODEL_VERSION, X0_ENTITY_KEY,
     X0_PREDICTION_AT, X0_HORIZON, X0_INPUT_CUT, X0_DATASET_VERSION,
     X0_RESULT_KIND, X0_RESULT_NUM, X0_RESULT_LABEL, X0_SCORE,
     X0_STATUS, X0_USE_STATUS, X0_INPUT_HASH) = (
  SELECT operation_id, model_task, model_version, entity_key,
         prediction_at, horizon, input_cut, dataset_version,
         result_kind, result_num, result_label, score,
         status, use_status, input_hash
  FROM EXAMEN_G9.DEV_I2.V_O2_CONTROL_FIXTURE
  WHERE fixture_id = 'X0_M1'
);
SET X0_RUN_ID = 'RUN-X0-M1-T1-20261206';
SET X0_GENERATED_AT = CURRENT_TIMESTAMP();

CALL EXAMEN_G9.DEV_I2.O2_REGISTER_CANDIDATE(
  $X0_RUN_ID, $X0_OPERATION_ID, $X0_MODEL_TASK, $X0_MODEL_VERSION, $X0_ENTITY_KEY,
  $X0_PREDICTION_AT, $X0_HORIZON, $X0_INPUT_CUT, $X0_DATASET_VERSION,
  $X0_GENERATED_AT, $X0_RESULT_KIND, $X0_RESULT_NUM, $X0_RESULT_LABEL,
  $X0_SCORE, $X0_STATUS, $X0_USE_STATUS, $X0_INPUT_HASH
);

SELECT
  'TEST_1_COUNTS' AS TEST_ID,
  COUNT(*) AS CANDIDATE_ROWS,
  COUNT(DISTINCT operation_id) AS DISTINCT_OPERATIONS,
  MIN(run_id) AS RUN_ID,
  MIN(dataset_version) AS DATASET_VERSION,
  MIN(TO_VARCHAR(generated_at)) AS GENERATED_AT,
  MIN(input_hash) AS INPUT_HASH,
  MIN(payload_hash) AS PAYLOAD_HASH
FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
WHERE operation_id = $X0_OPERATION_ID;

SELECT
  'TEST_1_CANONICAL' AS TEST_ID,
  tarea, modelo_version, entidad, instante, horizonte, corte,
  result_kind, result_num, result_label, score, status, use_status,
  run_id, operation_id, dataset_version, generated_at, input_hash
FROM EXAMEN_G9.DEV_I2.V_O2_CANDIDATO_CANONICO
WHERE operation_id = $X0_OPERATION_ID;

SELECT
  'TEST_1_AUDIT' AS TEST_ID,
  outcome,
  COUNT(*) AS N
FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
WHERE operation_id = $X0_OPERATION_ID
GROUP BY outcome
ORDER BY outcome;
