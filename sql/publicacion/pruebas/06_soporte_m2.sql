-- Soporte complementario · caso de control M2 (clasificación) descrito en COMMON.md.
-- Mismo esquema canónico: result_num NULL, result_label de catálogo sintético, score opcional.
-- No forma parte de las 5 pruebas de X0; valida que el procedimiento acepta ambos tasks.

SET (X0_M2_OPERATION_ID, X0_M2_MODEL_TASK, X0_M2_MODEL_VERSION, X0_M2_ENTITY_KEY,
     X0_M2_PREDICTION_AT, X0_M2_HORIZON, X0_M2_INPUT_CUT, X0_M2_DATASET_VERSION,
     X0_M2_RESULT_KIND, X0_M2_RESULT_NUM, X0_M2_RESULT_LABEL, X0_M2_SCORE,
     X0_M2_STATUS, X0_M2_USE_STATUS, X0_M2_INPUT_HASH) = (
  SELECT operation_id, model_task, model_version, entity_key,
         prediction_at, horizon, input_cut, dataset_version,
         result_kind, result_num, result_label, score,
         status, use_status, input_hash
  FROM EXAMEN_G9.DEV_I2.V_O2_CONTROL_FIXTURE
  WHERE fixture_id = 'X0_M2'
);
SET X0_M2_RUN_ID = 'RUN-X0-M2-T6-20261206';

CALL EXAMEN_G9.DEV_I2.O2_REGISTER_CANDIDATE(
  $X0_M2_RUN_ID, $X0_M2_OPERATION_ID, $X0_M2_MODEL_TASK, $X0_M2_MODEL_VERSION, $X0_M2_ENTITY_KEY,
  $X0_M2_PREDICTION_AT, $X0_M2_HORIZON, $X0_M2_INPUT_CUT, $X0_M2_DATASET_VERSION,
  CURRENT_TIMESTAMP(), $X0_M2_RESULT_KIND, $X0_M2_RESULT_NUM, $X0_M2_RESULT_LABEL,
  $X0_M2_SCORE, $X0_M2_STATUS, $X0_M2_USE_STATUS, $X0_M2_INPUT_HASH
);

SELECT
  'SUPPORT_M2' AS TEST_ID,
  tarea, modelo_version, entidad, instante, horizonte, corte,
  result_kind, result_num, result_label, score, status, use_status,
  run_id, operation_id, dataset_version, generated_at, input_hash
FROM EXAMEN_G9.DEV_I2.V_O2_CANDIDATO_CANONICO
WHERE operation_id = $X0_M2_OPERATION_ID;

SELECT
  'SUPPORT_M2_AUDIT' AS TEST_ID,
  outcome,
  COUNT(*) AS N
FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
WHERE operation_id = $X0_M2_OPERATION_ID
GROUP BY outcome
ORDER BY outcome;
