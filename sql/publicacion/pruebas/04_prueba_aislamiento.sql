-- Prueba 4 · aislamiento candidato vs. publicado aprobado.
-- La vista de consumo de I3 no debe exponer X0 (ni candidatos ni control sintético).
-- Esperado: 0 filas aprobadas para X0, aunque el candidato exista.

SET X0_OPERATION_ID = (
  SELECT operation_id FROM EXAMEN_G9.DEV_I2.V_O2_CONTROL_FIXTURE WHERE fixture_id = 'X0_M1'
);

SELECT
  'TEST_4' AS TEST_ID,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_APPROVED) AS APPROVED_ROWS_TOTAL,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_APPROVED
     WHERE operation_id = $X0_OPERATION_ID) AS X0_APPROVED_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_APPROVED
     WHERE model_task = 'M1' AND entity_key = 'TEST-001') AS X0_ENTITY_APPROVED_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.V_O2_CANDIDATO_CANONICO
     WHERE operation_id = $X0_OPERATION_ID) AS X0_CANDIDATE_ROWS,
  (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I2.O2_SCORING_PUBLISHED
     WHERE operation_id = $X0_OPERATION_ID) AS X0_PUBLISHED_ANY_SCOPE;
