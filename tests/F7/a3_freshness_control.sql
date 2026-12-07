-- Run with R_AUDITOR / WH_PC4 and query tag FIN-X0-A1-F7-I3.
-- The fixture ages its own GENERATED_AT by 25 h. It never writes to O2.
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I3.A2_MONITOR_ALERTS (
    run_id VARCHAR NOT NULL,
    scenario VARCHAR NOT NULL,
    condition VARCHAR NOT NULL,
    observed NUMBER(18, 6) NOT NULL,
    expected NUMBER(18, 6) NOT NULL,
    threshold NUMBER(18, 6) NOT NULL,
    unit VARCHAR NOT NULL,
    action VARCHAR NOT NULL,
    responsible VARCHAR NOT NULL,
    checked_at TIMESTAMP_NTZ NOT NULL
);

CREATE TEMPORARY TABLE EXAMEN_G9.DEV_I3.F7_CONTROL_CASE AS
SELECT CONCAT('F7-I3-', UUID_STRING()) AS run_id,
       COUNT(*) AS control_rows,
       HASH_AGG(PUBLICATION_ID, RUN_ID, OPERATION_ID, GENERATED_AT) AS fingerprint,
       SYSDATE() AS checked_at
FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL;

INSERT INTO EXAMEN_G9.DEV_I3.A2_MONITOR_ALERTS
    (run_id, scenario, condition, observed, expected, threshold,
     unit, action, responsible, checked_at)
WITH cases AS (
    SELECT run_id, 'NORMAL' AS scenario, checked_at, checked_at AS generated_at
    FROM EXAMEN_G9.DEV_I3.F7_CONTROL_CASE
    UNION ALL
    SELECT run_id, 'STALE_25H', checked_at, DATEADD(hour, -25, checked_at)
    FROM EXAMEN_G9.DEV_I3.F7_CONTROL_CASE
), measurements AS (
    SELECT run_id, scenario, checked_at, DATEDIFF(minute, generated_at, checked_at) AS age_minutes
    FROM cases
)
SELECT run_id, scenario, 'FRESHNESS', age_minutes, 0, 1440,
       'minutes', 'Verificar generación y revisar la publicación vigente antes de consumirla',
       'I2', checked_at
FROM measurements
WHERE age_minutes > 1440;

WITH alerts AS (
    SELECT COUNT(*) AS alert_count,
           COALESCE(COUNT_IF(scenario = 'NORMAL'), 0) AS normal_alerts,
           COUNT_IF(scenario = 'STALE_25H' AND condition = 'FRESHNESS'
                    AND observed = 1500 AND expected = 0 AND threshold = 1440
                    AND unit = 'minutes' AND action <> '' AND responsible = 'I2') AS expected_alerts,
           MAX(observed) AS observed_minutes,
           MAX(threshold) AS threshold_minutes,
           MAX(checked_at) AS checked_at
    FROM EXAMEN_G9.DEV_I3.A2_MONITOR_ALERTS
    WHERE run_id = (SELECT run_id FROM EXAMEN_G9.DEV_I3.F7_CONTROL_CASE)
), control AS (
    SELECT COUNT(*) AS control_rows,
           HASH_AGG(PUBLICATION_ID, RUN_ID, OPERATION_ID, GENERATED_AT) AS fingerprint
    FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL
)
SELECT fixture.run_id, LAST_QUERY_ID() AS alert_query_id, alerts.checked_at,
       alert_count, normal_alerts, expected_alerts, observed_minutes, threshold_minutes,
       control.control_rows,
       control.fingerprint = fixture.fingerprint AS control_unchanged,
       IFF(alert_count = 1 AND normal_alerts = 0 AND expected_alerts = 1
           AND fixture.control_rows = 1 AND control.control_rows = 1
           AND control.fingerprint = fixture.fingerprint, 'PASS', 'FAIL') AS result
FROM alerts CROSS JOIN control CROSS JOIN EXAMEN_G9.DEV_I3.F7_CONTROL_CASE fixture;
