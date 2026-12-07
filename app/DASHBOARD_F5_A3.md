# Tablero integrado · F5 y A3

El objeto `EXAMEN_G9.DEV_I3.FINSIGHT_DASHBOARD` usa warehouse runtime y
`WH_PC4`. El visitante se compara con la identidad autorizada de I3 en
`dashboard_access.json`, un archivo privado del paquete desplegado. La app
deniega el acceso antes de consultar datos si falta esa coincidencia.
El archivo de acceso se mantiene fuera de Git.

- **F5.** Seleccionar C1 o C2 y conservarlo al alternar el mes ordinal 11 y
  10 de la cohorte 7. En 11, la vista experimental debe entregar los dos
  agregados vigentes. En 10, cada tarea debe mostrar «Predicción no disponible»
  y el corte descriptivo debe seguir visible. El caso de restauración requiere
  observar el tablero durante la prueba aislada gobernada por I2.
- **A3.** La sección de frescura lee la alerta persistida de F7 y muestra la edad,
  el umbral, la acción y el responsable. El tablero solo consulta la tabla.
- **Fuentes.** El descriptivo usa `V_PC4_KPI_CORTE` para el perfil de ámbito
  completo. Los modelos usan `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` y se
  presentan como experimentales. La app muestra agregados de los modelos.

Para recrear el paquete, colocar `finsight_dashboard.py`, `x0_consumer.py`,
`environment.yml`, `pyproject.toml` y el JSON privado en el mismo prefijo del
stage interno `EXAMEN_G9.DEV_I3.FINSIGHT_DASHBOARD_SRC`. El JSON contiene el
campo `authorized_user` con la identidad exacta que devuelve
`st.user.user_name`. El punto de entrada es `finsight_dashboard.py`.

## Despliegue del 7 de diciembre de 2026

Las tres consultas compilaron con `R_AUDITOR`. Snowflake confirmó la versión
live a las 17:21:23 UTC, con `finsight_dashboard.py`,
`SYSTEM$WAREHOUSE_RUNTIME` y `WH_PC4`. El historial privado usa las etiquetas
`FIN-I3-DASHBOARD-DEPLOY` y `FIN-I3-DASHBOARD-LIVE`. La confirmación de
despliegue deja pendiente la observación en Snowsight de F5 visible y A3 visual.
