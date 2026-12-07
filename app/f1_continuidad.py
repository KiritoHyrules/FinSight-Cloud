"""Conciliación F1 de K03/K04 para el ámbito completo autorizado."""

import csv
from io import StringIO

import streamlit as st
from snowflake.snowpark.context import get_active_session

# Configurar únicamente en la copia privada de la app de conciliación.
FULL_SCOPE_USER = None
PERIOD = "period_1"

KPI_QUERY = """
/* FinSight F1: K03 y K04 en el periodo de la seleccion completa */
WITH period_check AS (
    SELECT TARGET_CUT_ID AS cut_id
    FROM PC4_G9_R20261206T160021.ANALYTICS.V_FACT_AHORRO_SELECCION
    WHERE TARGET_CUT_ID = ?
    GROUP BY TARGET_CUT_ID
    HAVING COUNT(DISTINCT PERIOD) = 1
       AND MIN(PERIOD) = ?
       AND COUNT(PERIOD) = COUNT(*)
)
SELECT k.CUT_ID, k.K03, k.K04
FROM PC4_G9_R20261206T160021.ANALYTICS.V_PC4_KPI_CORTE k
JOIN period_check p ON p.cut_id = k.CUT_ID
"""


def main():
    st.title("Conciliación histórica de ahorro")
    visitor = getattr(getattr(st, "user", None), "user_name", None)
    if not FULL_SCOPE_USER or visitor != FULL_SCOPE_USER:
        st.warning("Acceso denegado.")
        st.stop()

    cut = st.selectbox("Corte", ("C1", "C2"))
    st.write(f"Período {PERIOD} · Ámbito completo")
    try:
        rows = get_active_session().sql(KPI_QUERY, params=[cut, PERIOD]).collect()
    except Exception:
        st.error("No se pudo consultar el corte seleccionado.")
        st.stop()

    if len(rows) != 1 or rows[0]["K03"] is None or rows[0]["K04"] is None:
        st.warning("No hay un agregado único y completo para este corte y período.")
        st.stop()

    row = rows[0]
    st.table([{
        "Corte": row["CUT_ID"],
        "Período": PERIOD,
        "K03": f"{row['K03']:.8f}",
        "K04": f"{row['K04']:.8f}",
    }])
    output = StringIO(newline="")
    writer = csv.writer(output)
    writer.writerow(["cut_id", "period", "k03", "k04"])
    writer.writerow([row["CUT_ID"], PERIOD, row["K03"], row["K04"]])
    st.download_button("Descargar conciliación", output.getvalue(), f"f1_{cut}.csv", "text/csv")


if __name__ == "__main__":
    main()
