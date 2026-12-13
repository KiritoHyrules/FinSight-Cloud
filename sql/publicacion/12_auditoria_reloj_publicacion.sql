-- R4b · auditoría de solo lectura del reloj de publicación.
-- published_at es TIMESTAMP_NTZ y el procedimiento recibió CURRENT_TIMESTAMP()
-- (TIMESTAMP_LTZ) convertido a NTZ con la zona de sesión. La zona histórica no
-- se deduce de la zona actual: se contrasta con evidencia contemporánea.
-- No actualiza timestamps ni republica.

SELECT
  'CLOCK_CONTEXT' AS check_name,
  CURRENT_TIMESTAMP() AS current_ts_ltz,
  CURRENT_TIMESTAMP()::TIMESTAMP_NTZ AS current_ts_ntz_session,
  CONVERT_TIMEZONE('UTC', CURRENT_TIMESTAMP()) AS current_ts_utc_ntz;

SHOW PARAMETERS LIKE 'TIMEZONE' IN SESSION;

SELECT
  model_task,
  MIN(published_at) AS published_at_ntz,
  COUNT(*) AS rows_checked,
  COUNT(DISTINCT publication_id) AS publications
FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL
GROUP BY model_task
ORDER BY model_task;

-- Edad bajo dos interpretaciones, con ambos operandos en TIMESTAMP_NTZ UTC:
-- (a) el NTZ almacenado ya está en UTC; (b) el NTZ almacenado es hora de pared
-- de la sesión PST (UTC-8) y se convierte explícitamente a UTC.
WITH clock AS (
  SELECT CONVERT_TIMEZONE('UTC', CURRENT_TIMESTAMP())::TIMESTAMP_NTZ AS utc_now_ntz
)
SELECT
  model_task,
  MIN(published_at) AS published_at_ntz,
  MAX(utc_now_ntz) AS utc_now_ntz,
  DATEDIFF('minute', MIN(published_at), MAX(utc_now_ntz)) AS age_min_if_stored_utc,
  DATEDIFF('minute',
    CONVERT_TIMEZONE('America/Los_Angeles', 'UTC', MIN(published_at)),
    MAX(utc_now_ntz)) AS age_min_if_stored_pst
FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL
CROSS JOIN clock
GROUP BY model_task
ORDER BY model_task;
