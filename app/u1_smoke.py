"""Control sintético para el runtime warehouse de Streamlit in Snowflake."""

import csv
from io import StringIO

import streamlit as st
from snowflake.snowpark.context import get_active_session

# Configurar únicamente en la copia privada desplegada en Snowflake.
AUTHORIZED_USER = None
RESTRICTED_USER = None

CONTROL_QUERY = """
/* FinSight U1: control sintético */
WITH fixture AS (
    SELECT column1 AS scope, column2 AS units
    FROM VALUES ('Compartido', 7), ('Reservado', 13)
)
SELECT scope, SUM(units) AS units
FROM fixture
WHERE (scope = 'Compartido' OR (? = 'Completo' AND scope = 'Reservado'))
  AND (? = 'Todos' OR scope = ?)
GROUP BY scope
ORDER BY scope
"""


def main():
    st.title("FinSight Cloud · U1")
    st.caption("Prueba de acceso con datos sintéticos")

    if not AUTHORIZED_USER or not RESTRICTED_USER or AUTHORIZED_USER == RESTRICTED_USER:
        st.error("Prueba pendiente de configuración.")
        st.stop()

    viewer = getattr(getattr(st, "user", None), "user_name", None)
    if not isinstance(viewer, str) or not viewer:
        st.error("Snowflake no entregó la identidad del visitante. Acceso denegado.")
        st.caption(f"Streamlit {st.__version__}")
        st.stop()

    if viewer == AUTHORIZED_USER:
        profile = "Completo"
    elif viewer == RESTRICTED_USER:
        profile = "Restringido"
    else:
        st.warning("Snowflake entregó una identidad que no está habilitada para este control. Acceso denegado.")
        st.stop()

    st.write(f"Perfil de control: {profile}")
    scope = st.selectbox("Ámbito de control", ["Todos", "Compartido", "Reservado"])
    try:
        rows = get_active_session().sql(CONTROL_QUERY, params=[profile, scope, scope]).collect()
    except Exception:
        st.error("La consulta de control falló. Registra el intento con el responsable.")
        st.stop()

    if not rows:
        st.info("Sin filas visibles para esta selección.")
        st.stop()

    st.metric("Total visible", sum(row["UNITS"] for row in rows))
    st.table([{"Ámbito": row["SCOPE"], "Unidades": row["UNITS"]} for row in rows])

    export = StringIO(newline="")
    writer = csv.writer(export)
    writer.writerow(["ambito", "unidades"])
    writer.writerows((row["SCOPE"], row["UNITS"]) for row in rows)
    st.download_button("Descargar CSV de control", export.getvalue(), "u1_control.csv", "text/csv")


if __name__ == "__main__":
    main()
