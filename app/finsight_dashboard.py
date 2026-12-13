"""Owner-rights dashboard with server-side scopes and selection exports."""
import csv
import json
from io import StringIO
from pathlib import Path

import streamlit as st
from snowflake.snowpark.context import get_active_session

from x0_consumer import matches_publication

KPIS = ("K01", "K02", "K03", "K04", "K05", "K06")
PERIOD = "period_1"
KPI_QUERY = """
WITH selection AS (
    SELECT ?::VARCHAR AS CUT_ID, ?::VARCHAR AS PERIOD,
           ?::VARCHAR AS SCOPE_1, ?::VARCHAR AS SCOPE_2
),
savings_scope AS (
    SELECT COUNT(DISTINCT a.AUTH_SEGMENT_ID) AS SCOPES,
           COUNT_IF(a.PERIOD IS NULL OR a.PERIOD <> s.PERIOD
                    OR a.AUTH_SEGMENT_ID IS NULL
                    OR a.AUTH_SEGMENT_ID NOT IN (s.SCOPE_1, s.SCOPE_2)) AS OTHER_ROWS
    FROM PC4_G9_R20261206T160021.ANALYTICS.V_DETALLE_AHORRO_ACL a
    JOIN selection s ON a.CUT_ID = s.CUT_ID
),
digital_scope AS (
    SELECT COUNT(DISTINCT d.AUTH_SEGMENT_ID) AS SCOPES,
           COUNT_IF(d.PERIOD IS NULL OR d.PERIOD <> s.PERIOD
                    OR d.AUTH_SEGMENT_ID IS NULL
                    OR d.AUTH_SEGMENT_ID NOT IN (s.SCOPE_1, s.SCOPE_2)) AS OTHER_ROWS
    FROM PC4_G9_R20261206T160021.ANALYTICS.V_DETALLE_DIGITAL_ACL d
    JOIN selection s ON d.CUT_ID = s.CUT_ID
)
SELECT k.CUT_ID, k.K01, k.K02, k.K03, k.K04, k.K05, k.K06
FROM PC4_G9_R20261206T160021.ANALYTICS.V_PC4_KPI_CORTE_ACL k
JOIN selection s ON k.CUT_ID = s.CUT_ID
CROSS JOIN savings_scope a
CROSS JOIN digital_scope d
WHERE a.SCOPES = 2 AND COALESCE(a.OTHER_ROWS, 0) = 0
  AND d.SCOPES = 2 AND COALESCE(d.OTHER_ROWS, 0) = 0
"""
SAVINGS_DETAIL = """
    SELECT CLIENTE_ID, MONTH_NUMBER, PRODUCT_CODE, INDICE_AHORRO
    FROM PC4_G9_R20261206T160021.ANALYTICS.V_DETALLE_AHORRO_ACL
    WHERE CUT_ID = ? AND PERIOD = ?
      AND AUTH_SEGMENT_ID IN (?, ?)
      AND MONTH_NUMBER IN (11, 12) AND INDICE_AHORRO > 0
"""
SEGMENT_KPI_QUERY = f"""
WITH detail AS ({SAVINGS_DETAIL}),
monthly AS (
    SELECT CLIENTE_ID, MONTH_NUMBER, SUM(INDICE_AHORRO) AS SAVINGS
    FROM detail
    GROUP BY CLIENTE_ID, MONTH_NUMBER
),
pairs AS (
    SELECT MAX(IFF(MONTH_NUMBER = 11, SAVINGS, NULL)) AS S11,
           MAX(IFF(MONTH_NUMBER = 12, SAVINGS, NULL)) AS S12
    FROM monthly
    GROUP BY CLIENTE_ID
)
SELECT AVG(IFF(S12 < S11, 1, 0)) AS K03,
       AVG((S12 - S11) / NULLIF(S11, 0)) AS K04
FROM pairs
WHERE S11 > 0 AND S12 IS NOT NULL
HAVING COUNT(*) > 0
"""
SAVINGS_DETAIL_QUERY = f"""
WITH detail AS ({SAVINGS_DETAIL})
SELECT PRODUCT_CODE, COUNT(*) AS SAVINGS_ROWS, SUM(INDICE_AHORRO) AS SAVINGS_SUM
FROM detail
WHERE MONTH_NUMBER = ?
GROUP BY PRODUCT_CODE
ORDER BY PRODUCT_CODE
"""
ORDINAL_QUERY = """
WITH ordinal AS (
    SELECT *
    FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL
    WHERE MODEL_TASK IN ('M1', 'M2')
)
SELECT MODEL_TASK, MIN(MODEL_VERSION) AS MODEL_VERSION,
       MIN(DATASET_VERSION) AS DATASET_VERSION, MIN(INPUT_CUT) AS INPUT_CUT,
       MIN(AXIS_VERSION) AS AXIS_VERSION, MIN(PREDICTION_COHORT) AS PREDICTION_COHORT,
       MIN(PREDICTION_MONTH) AS PREDICTION_MONTH, MIN(PREDICTION_AT) AS PREDICTION_AT,
       MIN(STATUS) AS STATUS, MIN(HORIZON) AS HORIZON,
       MIN(PUBLISHED_AT) AS PUBLISHED_AT, COUNT(*) AS ROW_COUNT,
       AVG(RESULT_NUM) AS MEAN_NUM,
       COUNT(CASE WHEN RESULT_LABEL = 'INDEX_LOW' THEN 1 END) AS INDEX_LOW,
       COUNT(CASE WHEN RESULT_LABEL = 'INDEX_MID' THEN 1 END) AS INDEX_MID,
       COUNT(CASE WHEN RESULT_LABEL = 'INDEX_HIGH' THEN 1 END) AS INDEX_HIGH
FROM ordinal
GROUP BY MODEL_TASK
HAVING COUNT(DISTINCT ENTITY_KEY) = COUNT(*)
   AND COUNT(DISTINCT PUBLICATION_ID, OPERATION_ID) = 1
   AND COUNT(DISTINCT MODEL_VERSION) = 1
   AND COUNT(DISTINCT PUBLISHED_AT) = 1
   AND COUNT(CASE WHEN NOT COALESCE(
       PUBLICATION_ID IS NOT NULL AND OPERATION_ID IS NOT NULL
       AND MODEL_VERSION IS NOT NULL AND PUBLISHED_AT IS NOT NULL
       AND STATUS = 'PUBLISHED' AND USE_STATUS = 'EXPERIMENTAL'
       AND PUBLICATION_SCOPE = 'EXPERIMENTAL_ORDINAL'
       AND INSTANT_KIND = 'ORDINAL_EXPERIMENTAL'
       AND DATASET_VERSION = 'm1-liab-v1'
       AND AXIS_VERSION = 'ordinal-cohort-month/v1'
       AND PREDICTION_AT IS NULL AND PREDICTION_COHORT = 7 AND PREDICTION_MONTH = ?
       AND SCORE IS NULL
       AND ((MODEL_TASK = 'M1' AND HORIZON = 'P1M' AND RESULT_KIND = 'QUANTITATIVE'
             AND INPUT_CUT = 'm1-scoring-ordinal-cohort7-month11-v1'
             AND RESULT_LABEL IS NULL AND RESULT_NUM IS NOT NULL
             AND RESULT_NUM NOT IN ('NaN'::FLOAT, 'inf'::FLOAT, '-inf'::FLOAT))
         OR (MODEL_TASK = 'M2' AND HORIZON = 'ASSIGN' AND RESULT_KIND = 'SEGMENT'
             AND INPUT_CUT = 'm2-savings-ordinal-v1'
             AND RESULT_LABEL IN ('INDEX_LOW', 'INDEX_MID', 'INDEX_HIGH')
             AND RESULT_NUM IS NULL)), FALSE) THEN 1 END) = 0
"""
ALERT_QUERY = """
SELECT CHECKED_AT, CONDITION, OBSERVED, EXPECTED, THRESHOLD, UNIT, ACTION, RESPONSIBLE
FROM EXAMEN_G9.DEV_I3.A2_MONITOR_ALERTS
WHERE SCENARIO = 'STALE_25H' AND CONDITION = 'FRESHNESS'
ORDER BY CHECKED_AT DESC, RUN_ID DESC
LIMIT 1
"""
# Frescura real de la publicación vigente. published_at es TIMESTAMP_NTZ y se
# guardó con la zona de sesión (America/Los_Angeles, evidencia contemporánea).
# Se muestran dos lecturas: la soportada (LA -> UTC) y la alternativa (NTZ ya
# en UTC). No se actualiza published_at ni se republica.
REAL_FRESHNESS_QUERY = """
SELECT
  MIN(PUBLISHED_AT) AS PUBLISHED_AT,
  COUNT(*) AS ROW_COUNT,
  DATEDIFF('minute',
    CONVERT_TIMEZONE('America/Los_Angeles', 'UTC', MIN(PUBLISHED_AT)),
    CONVERT_TIMEZONE('UTC', CURRENT_TIMESTAMP())::TIMESTAMP_NTZ) AS AGE_MIN_PST,
  DATEDIFF('minute',
    MIN(PUBLISHED_AT),
    CONVERT_TIMEZONE('UTC', CURRENT_TIMESTAMP())::TIMESTAMP_NTZ) AS AGE_MIN_UTC,
  CURRENT_TIMESTAMP() AS SESSION_TS
FROM EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL
WHERE MODEL_TASK IN ('M1', 'M2')
"""


def viewer_scope():
    viewer = getattr(getattr(st, "user", None), "user_name", None)
    if not viewer:
        return None
    try:
        profile = json.loads(Path(__file__).with_name("dashboard_access.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    if not isinstance(profile, dict):
        return None
    viewers = profile.get("viewers")
    grant = viewers.get(viewer) if isinstance(viewers, dict) else None
    if not isinstance(grant, dict):
        return None
    if grant.get("scope") == "full" and set(grant) == {"scope", "auth_segment_ids"}:
        keys = grant["auth_segment_ids"]
        if (isinstance(keys, list) and len(keys) == 2
                and all(isinstance(key, str) and bool(key.strip()) for key in keys)
                and keys[0] != keys[1]):
            return "full", (keys[0], keys[1])
    if grant.get("scope") == "segment" and set(grant) == {"scope", "auth_segment_id"}:
        segment = grant["auth_segment_id"]
        if isinstance(segment, str) and segment.strip():
            return "segment", (segment, segment)
    return None


def read_rows(session, query, params=None):
    try:
        return session.sql(query, params=params).collect()
    except Exception:
        st.error("No se pudo consultar esta sección.")
        return None


def show_descriptive(session, cut, scope):
    kind, auth_keys = scope
    params = [cut, PERIOD, *auth_keys]
    if kind == "full":
        rows = read_rows(session, KPI_QUERY, params)
        keys = KPIS
    else:
        rows = read_rows(session, SEGMENT_KPI_QUERY, params)
        keys = ("K03", "K04")
    if not rows or len(rows) != 1:
        st.info("KPIs descriptivos no disponibles para este corte.")
        return {}
    row = rows[0]
    for start in range(0, len(keys), 3):
        group = keys[start : start + 3]
        for card, key in zip(st.columns(len(group)), group):
            value = row[key]
            card.metric(key, "Sin dato" if value is None else f"{value:.8f}")
    return {key: row[key] for key in keys}


def show_savings_detail(session, cut, scope):
    if not st.checkbox("Explorar detalle de ahorro de K03 y K04"):
        return
    month = st.selectbox("Mes de ahorro", (11, 12))
    st.caption("Ahorro positivo por producto. K03 y K04 comparan clientes con ahorro en ambos meses.")
    rows = read_rows(session, SAVINGS_DETAIL_QUERY, [cut, PERIOD, *scope[1], month])
    if rows is None:
        return
    if not rows:
        st.info("Sin detalle de ahorro disponible para esta selecci?n.")
        return
    st.table([
        {"Producto": row["PRODUCT_CODE"], "Filas de ahorro": row["SAVINGS_ROWS"],
         "Suma del índice de ahorro": row["SAVINGS_SUM"]}
        for row in rows
    ])


def show_experimental(session, month):
    rows = read_rows(session, ORDINAL_QUERY, [month])
    if rows is None:
        return None
    summaries = {row["MODEL_TASK"]: {k.lower(): v for k, v in row.as_dict().items()} for row in rows}
    displayed = {}
    tasks = (
        ("M1", "P1M", "m1-scoring-ordinal-cohort7-month11-v1", "M1 · Estimación del índice de ahorro"),
        ("M2", "ASSIGN", "m2-savings-ordinal-v1", "M2 · Segmentación de ahorro"),
    )
    for column, (task, horizon, input_cut, title) in zip(st.columns(2), tasks):
        with column:
            st.subheader(title)
            summary = summaries.get(task)
            expected = {
                "model_task": task,
                "dataset_version": "m1-liab-v1",
                "input_cut": input_cut,
                "horizon": horizon,
                "axis_version": "ordinal-cohort-month/v1",
                "prediction_at": None,
                "prediction_cohort": 7,
                "prediction_month": month,
            }
            if not summary or not matches_publication(summary, expected):
                st.info("Predicción no disponible")
                continue
            st.caption(f"{summary['model_version']} · {horizon}")
            st.caption(f"Publicada {summary['published_at']} · zona sin consignar")
            count = summary["row_count"]
            displayed[task] = {
                key: summary[key]
                for key in ("model_version", "dataset_version", "input_cut", "axis_version",
                            "horizon", "published_at", "row_count")
            }
            st.write(f"{count:,} entidades".replace(",", " "))
            if task == "M1":
                st.metric("Índice medio estimado", f"{summary['mean_num']:.6f}")
                displayed[task]["mean_num"] = summary["mean_num"]
            else:
                segments = [
                    {"Segmento": label, "Entidades": summary[label.lower()],
                     "Participación": f"{summary[label.lower()] / count:.2%}"}
                    for label in ("INDEX_LOW", "INDEX_MID", "INDEX_HIGH")
                ]
                st.table(segments)
                for segment in segments:
                    label = segment["Segmento"].lower()
                    displayed[task][label] = segment["Entidades"]
                    displayed[task][f"{label}_share"] = segment["Entidades"] / count
    return displayed


def selection_csv(cut, month, scope, kpis, predictions):
    values = {
        "cut_id": cut,
        "period": PERIOD,
        "scope": scope[0],
        **kpis,
    }
    if scope[0] == "segment":
        values.update(
            auth_segment_id=scope[1][0],
            savings_month_from=11,
            savings_month_to=12,
        )
    if predictions is not None:
        values.update(prediction_cohort=7, prediction_month=month)
        for task in ("M1", "M2"):
            summary = predictions.get(task)
            values[f"{task}_status"] = "EXPERIMENTAL" if summary else "UNAVAILABLE"
            if summary:
                values.update({f"{task}_{key}": value for key, value in summary.items()})
    output = StringIO(newline="")
    writer = csv.DictWriter(output, fieldnames=list(values))
    writer.writeheader()
    writer.writerow(values)
    return output.getvalue()


def show_alert(session):
    rows = read_rows(session, ALERT_QUERY)
    if not rows:
        st.info("No hay una alerta de frescura disponible para mostrar.")
        return
    alert = rows[0]
    st.warning(
        f"Frescura · {alert['OBSERVED']:g} min observados · "
        f"umbral {alert['THRESHOLD']:g} min"
    )
    st.write(alert["ACTION"])
    st.caption(f"Responsable {alert['RESPONSIBLE']} · {alert['CHECKED_AT']} UTC")


def show_real_freshness(session):
    rows = read_rows(session, REAL_FRESHNESS_QUERY)
    if not rows:
        st.info("No hay una publicación vigente para evaluar frescura.")
        return
    row = rows[0]
    age = row["AGE_MIN_PST"]
    alternative = row["AGE_MIN_UTC"]
    threshold = 1440
    if age is None:
        st.info("Frescura real no evaluable: published_at ausente.")
        return
    message = f"Frescura real · {age:g} min observados · umbral {threshold:g} min"
    if age > threshold:
        st.warning(message)
        st.write("Acción: marcar la publicación como obsoleta; no promover nuevas "
                 "corridas sin revisar el corte. Responsable: I2.")
    else:
        st.success(message)
    st.caption("Zona histórica soportada: America/Los_Angeles (UTC−8), según evidencia "
               "contemporánea. La zona de la sesión actual no acredita la histórica.")
    if alternative is not None:
        st.caption(f"Si el TIMESTAMP_NTZ se interpretara como UTC, la edad sería "
                   f"{alternative:g} min; ambas lecturas se muestran separadas.")
    st.caption(f"Sesión actual: {row['SESSION_TS']} · published_at: {row['PUBLISHED_AT']} "
               "· no se modificó el timestamp ni se republicó.")
    st.caption("Evidencia: docs/evidencias/A1_A2_monitoreo_I2.md §Revalidación 2026-12-12.")


def main():
    st.set_page_config(page_title="FinSight Cloud", layout="wide")
    st.title("FinSight Cloud")
    scope = viewer_scope()
    if scope is None:
        st.warning("Acceso denegado.")
        st.stop()

    session = get_active_session()
    st.header("KPIs descriptivos")
    cut = st.selectbox("Corte BI", ("C1", "C2"), index=1)
    st.caption(f"Período {PERIOD} · " + ("Ámbito completo" if scope[0] == "full" else
                                       "Segmento autorizado · meses 11–12"))
    kpis = show_descriptive(session, cut, scope)
    if kpis:
        show_savings_detail(session, cut, scope)

    month = None
    predictions = None
    if scope[0] == "full":
        st.header("Publicaciones experimentales")
        month = st.selectbox("Mes ordinal de la cohorte 7", (11, 10))
        predictions = show_experimental(session, month)

        st.header("Frescura real de la publicación vigente")
        st.caption("Cálculo de solo lectura; no actualiza published_at ni republica")
        show_real_freshness(session)

        st.header("Alerta de frescura")
        st.caption("Escenario controlado F7")
        show_alert(session)

    if kpis and (scope[0] == "segment" or predictions is not None):
        st.download_button(
            "Descargar selección en CSV",
            selection_csv(cut, month, scope, kpis, predictions),
            f"finsight_{cut}.csv",
            "text/csv",
        )


if __name__ == "__main__":
    main()
