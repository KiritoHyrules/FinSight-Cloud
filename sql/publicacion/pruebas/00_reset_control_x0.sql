-- Reinicio controlado SOLO de fixtures sintéticos X0/X0_M2 en EXAMEN_G9.DEV_I2.
-- No toca PC4/PC3, no toca DEV_I1/DEV_I3/INTEGRACION ni datos reales.
-- La auditoría de producción es append-only; este reset solo limpia control de pruebas.
-- Regla I3: el puntero de consumo (pointer_scope='CONSUMER') es intocable aquí.
-- Solo se reinicia el puntero de control (pointer_scope='CONTROL') y sus datos X0.

CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I2.O2_RESET_CONTROL_X0()
RETURNS VARCHAR
LANGUAGE SQL
AS $$
DECLARE
  V_X0_M1 VARCHAR;
  V_X0_M2 VARCHAR;
BEGIN
  SELECT MAX(operation_id)
    INTO :V_X0_M1
    FROM EXAMEN_G9.DEV_I2.V_O2_CONTROL_FIXTURE
    WHERE fixture_id = 'X0_M1';

  SELECT MAX(operation_id)
    INTO :V_X0_M2
    FROM EXAMEN_G9.DEV_I2.V_O2_CONTROL_FIXTURE
    WHERE fixture_id = 'X0_M2';

  DELETE FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
  WHERE operation_id IN (:V_X0_M1, :V_X0_M2);

  DELETE FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
  WHERE operation_id IN (:V_X0_M1, :V_X0_M2);

  DELETE FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
  WHERE operation_id IN (:V_X0_M1, :V_X0_M2);

  DELETE FROM EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY
  WHERE operation_id IN (:V_X0_M1, :V_X0_M2);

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
    AND COALESCE(pointer_scope, publication_scope) = 'CONTROL';

  RETURN 'RESET_CONTROL_X0';
END;
$$;

CALL EXAMEN_G9.DEV_I2.O2_RESET_CONTROL_X0();

SELECT
  'RESET_X0' AS STEP,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_CANDIDATE
     WHERE operation_id IN (
       SELECT operation_id FROM EXAMEN_G9.DEV_I2.V_O2_CONTROL_FIXTURE
       WHERE fixture_id IN ('X0_M1', 'X0_M2'))) AS CANDIDATE_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
     WHERE operation_id IN (
       SELECT operation_id FROM EXAMEN_G9.DEV_I2.V_O2_CONTROL_FIXTURE
       WHERE fixture_id IN ('X0_M1', 'X0_M2'))) AS PUBLISHED_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_REGISTRY
     WHERE operation_id IN (
       SELECT operation_id FROM EXAMEN_G9.DEV_I2.V_O2_CONTROL_FIXTURE
       WHERE fixture_id IN ('X0_M1', 'X0_M2'))) AS REGISTRY_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_OPERATION_AUDIT
     WHERE operation_id IN (
       SELECT operation_id FROM EXAMEN_G9.DEV_I2.V_O2_CONTROL_FIXTURE
       WHERE fixture_id IN ('X0_M1', 'X0_M2'))) AS AUDIT_ROWS;

SELECT
  'RESET_X0_POINTERS' AS STEP,
  pointer_scope,
  pointer_state,
  operation_id,
  publication_id,
  lock_version
FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
ORDER BY pointer_scope;
