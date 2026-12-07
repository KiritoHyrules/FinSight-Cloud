-- O2 · fixtures sintéticos de control y punteros independientes.
-- X0 (M1) y X0_M2 (M2) son datos de control; no son predicciones reales ni evaluación.
-- No mezclar sus métricas con el caso real. La vista no es interfaz de consumo.

CREATE OR REPLACE VIEW EXAMEN_G9.DEV_I2.V_O2_CONTROL_FIXTURE AS
WITH base AS (
  SELECT
    'X0_M1' AS fixture_id,
    'M1' AS model_task,
    'demo-v1' AS model_version,
    'TEST-001' AS entity_key,
    TO_TIMESTAMP_NTZ('2026-01-01T00:00:00') AS prediction_at,
    'P1M' AS horizon,
    'TEST-C1' AS input_cut,
    'X0-DS-20261206' AS dataset_version,
    'QUANTITATIVE' AS result_kind,
    2.5::FLOAT AS result_num,
    NULL::VARCHAR AS result_label,
    NULL::FLOAT AS score,
    'CANDIDATE' AS status,
    'EXPERIMENTAL' AS use_status,
    'X0-M1|M1|demo-v1|TEST-001|2026-01-01T00:00:00Z|P1M|TEST-C1|X0-DS-20261206' AS input_canonical
  UNION ALL
  SELECT
    'X0_M2',
    'M2',
    'demo-v1',
    'TEST-002',
    TO_TIMESTAMP_NTZ('2026-01-01T00:00:00'),
    'P1M',
    'TEST-C1',
    'X0-DS-20261206',
    'CLASS',
    NULL::FLOAT,
    'HIGH'::VARCHAR,
    0.83::FLOAT,
    'CANDIDATE',
    'EXPERIMENTAL',
    'X0-M2|M2|demo-v1|TEST-002|2026-01-01T00:00:00Z|P1M|TEST-C1|X0-DS-20261206'
)
SELECT
  fixture_id,
  model_task,
  model_version,
  entity_key,
  prediction_at,
  horizon,
  input_cut,
  dataset_version,
  result_kind,
  result_num,
  result_label,
  score,
  status,
  use_status,
  input_canonical,
  SHA2(input_canonical, 256) AS input_hash,
  EXAMEN_G9.DEV_I2.O2_DERIVE_OPERATION_ID(
    model_task, model_version, dataset_version, input_cut, prediction_at, horizon,
    SHA2(input_canonical, 256)
  ) AS operation_id
FROM base;

-- Puntero descriptivo/BI: referencia independiente a C2.
MERGE INTO EXAMEN_G9.DEV_I2.O2_CONTINUITY_POINTER t
USING (SELECT 'BI_CONTINUITY' AS pointer_name) s
  ON t.pointer_name = s.pointer_name
WHEN MATCHED THEN UPDATE SET
  continuity_cut = 'C2',
  attempt_id = 'ATT_SUB_CRASH',
  lock_version = 3,
  source_object = 'PC4_G9_R20261206T160021.ANALYTICS.V_PC4_PUBLICATION_STATUS',
  observed_at = CURRENT_TIMESTAMP(),
  updated_at = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (
  pointer_name, continuity_cut, attempt_id, lock_version, source_object, observed_at, updated_at
) VALUES (
  'BI_CONTINUITY', 'C2', 'ATT_SUB_CRASH', 3,
  'PC4_G9_R20261206T160021.ANALYTICS.V_PC4_PUBLICATION_STATUS',
  CURRENT_TIMESTAMP(), CURRENT_TIMESTAMP()
);

-- Puntero predictivo. CONSUMER y CONTROL conservan una fila por alcance; la
-- publicación mueve solo el alcance correspondiente sin tocar el BI ni el otro
-- alcance, así un puntero CONSUMER vigente nunca es reiniciado por X0.
MERGE INTO EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER t
USING (
  SELECT 'PREDICTIVE' AS pointer_name, column1 AS pointer_scope
  FROM VALUES ('CONSUMER'), ('CONTROL')
) s
  ON t.pointer_name = s.pointer_name
 AND t.pointer_scope = s.pointer_scope
WHEN NOT MATCHED THEN INSERT (
  pointer_name, pointer_scope, pointer_state, updated_at, lock_version
) VALUES (
  'PREDICTIVE', s.pointer_scope, 'GOVERNED_EMPTY', CURRENT_TIMESTAMP(), 0
);

-- EXPERIMENTAL_ORDINAL: una fila vigente por model_task, de modo que publicar M2 no
-- desplaza a M1 ni viceversa. Se retira la fila heredada vacía sin model_task y se
-- siembran M1 y M2 si faltan.
DELETE FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER
WHERE pointer_name = 'PREDICTIVE'
  AND pointer_scope = 'EXPERIMENTAL_ORDINAL'
  AND model_task IS NULL
  AND pointer_state = 'GOVERNED_EMPTY';

INSERT INTO EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER (
  pointer_name, pointer_scope, model_task, pointer_state, updated_at, lock_version
)
SELECT 'PREDICTIVE', 'EXPERIMENTAL_ORDINAL', tasks.model_task,
       'GOVERNED_EMPTY', CURRENT_TIMESTAMP(), 0
FROM (SELECT 'M1' AS model_task UNION ALL SELECT 'M2') tasks
WHERE NOT EXISTS (
  SELECT 1 FROM EXAMEN_G9.DEV_I2.O2_PREDICTIVE_POINTER p
  WHERE p.pointer_name = 'PREDICTIVE'
    AND p.pointer_scope = 'EXPERIMENTAL_ORDINAL'
    AND p.model_task = tasks.model_task
);
