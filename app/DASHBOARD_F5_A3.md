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

## Verificación de las consultas del tablero

I3 ejecutó el SQL del tablero desplegado con `R_AUDITOR`, roles secundarios
desactivados y `WH_PC4`. El historial restringido con la etiqueta
`FIN-I3-DASHBOARD-ACCEPTANCE-SQL` permite recuperar los QID, la identidad y
las marcas de tiempo. La primera consulta auxiliar de metadatos falló al
compilar. El lote de aceptación SQL se completó en una sesión posterior.

| Control | Esperado | Observado |
|---|---|---|
| Cohorte 7, mes ordinal 11 | Una publicación experimental vigente por tarea | M1 P1M, 86 516 filas; M2 V1 ASSIGN, 84 220 filas; ambas `PUBLISHED` |
| Cohorte 7, mes ordinal 10 | Sin selección predictiva compatible | 0 filas experimentales |
| Corte descriptivo C2 | Una fila de KPI descriptivos | 1 fila en la consulta descriptiva independiente |
| Alerta A3 persistida | Una alerta con 1 500 min, umbral 1 440 min, acción y responsable I2 | 1 alerta coincidente |

La evidencia corresponde a las consultas del tablero. F5 visible y A3 visual
siguen en `PARTIAL`. La revisión en Snowsight debe mostrar el mes incompatible,
la conservación del corte BI, la alerta A3 y la restauración de la publicación
en la prueba aislada coordinada por I2. El acceso del evaluador requiere
comprobar la identidad exacta autorizada en la configuración privada.

F1 segmentado sigue en `PARTIAL` hasta conciliar la pantalla y el CSV con el
oráculo protegido. F6 requiere los ámbitos aprobados para ambas identidades
y su validación en consultas, totales y exportaciones. F8 requiere dos trazas
del participante en B6. El tablero actual admite una sola identidad y presenta
los KPI descriptivos globales.

## Control de ámbitos y exportación pendientes de despliegue

Configurar en el JSON privado un objeto `viewers` con las identidades exactas
confirmadas por I2. Cada identidad debe tener `{"scope": "full"}` o
`{"scope": "segment", "auth_segment_id": "<clave gobernada>"}`.
El campo anterior `authorized_user` se acepta solo cuando `viewers` está ausente.
La consulta restringida liga corte, período y clave de ámbito antes de agregar
el detalle protegido. Su pantalla y CSV incluyen K03/K04 de los meses 11–12.
Las publicaciones ordinales y la alerta se consultan en el ámbito completo.

Para F8, usar el perfil de ámbito completo y ejecutar C1 y C2 con cohorte 7,
mes 11. Descargar el CSV en cada selección y asociarlo a la decisión de B6.
El CSV usa los agregados de la pantalla e incluye corte, período y metadatos
de los modelos disponibles. Validar el acceso del participante y el rol
efectivo del propietario de la app al desplegar la nueva versión.
