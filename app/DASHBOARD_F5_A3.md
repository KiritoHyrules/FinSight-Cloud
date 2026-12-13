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

## Cierre posterior al PR #30

El 7 de diciembre a las 18:48 UTC se verificaron en el paquete live los
archivos de la revisión `210a05f` y del JSON privado con tres viewers. Esta
verificación cubre los archivos desplegados. F6 exige además dos sesiones
reales y resultados de la ACL efectiva. Un viewer completo adicional
participó en F8 y su evidencia está registrada en B5 y B6.

La revisión de cierre requiere `viewers` en el archivo privado. Cada viewer
completo necesita `{"scope": "full", "auth_segment_ids": ["<clave de U>",
"<clave de V>"]}`. El restringido necesita `{"scope": "segment",
"auth_segment_id": "<clave de U>"}`. Las claves son las que devuelve
`AUTH_SEGMENT_ID` en las vistas gobernadas. U y V son etiquetas de los
ámbitos acordados. El CSV restringido incluye `auth_segment_id` y los límites
de meses. En la pantalla, «Explorar detalle de ahorro de K03 y K04» muestra por
mes el recuento y la suma del índice por producto, con corte, período y claves
de ámbito ligados en SQL.

- **F1.** En C1 y C2, verificar que la ACL del propietario cubre U+V en ahorro
  y digital para `period_1`. Comparar los seis valores del perfil completo
  con la vista ACL del mismo ámbito. Conciliar K03/K04 contra el oráculo
  independiente en cada población con tolerancia absoluta `1e-6`. Para cada
  mes 11 y 12, sumar el detalle de productos y comparar filas y suma con
  `V_AG_AHORRO_CORTE_ACL`. Conservar pantalla y CSV del mismo corte y perfil.
- **F6.** Abrir el perfil completo y el restringido en sesiones independientes.
  En ambos cortes, conciliar pantalla, detalle y CSV. Para el restringido,
  verificar la exportación con la clave de U, la exclusión de V y la
  indisponibilidad de publicaciones y alerta reservadas al perfil completo.
- **F5.** La verificación de solo lectura del 7 de diciembre confirmó dos
  publicaciones en mes ordinal 11 y cero en mes 10. Con C2 fijo, observar
  11 → 10 → 11 en Snowsight, luego comprobar la versión que reaparece y el
  descriptivo intacto durante la restauración aislada coordinada por I2.
- **F7.** El caso controlado obtuvo `PASS` en Snowflake. La lectura posterior
  confirmó la alerta persistida de 1500 frente a 1440 minutos y su acción
  con responsable I2. B5 recoge la confirmación visual del participante
  en el tablero.
- **T2 · frescura real.** El 2026-12-13 la consulta real devolvió
  `AGE_MIN_PST = 7 991` y `AGE_MIN_UTC = 8 471` para la publicación del
  07/12 (`published_at = 2026-12-07 08:24:38.466`), con sesión
  `America/Los_Angeles`; ambas lecturas superan el umbral de 1 440 min.
  `finsight_dashboard.py` incorpora `REAL_FRESHNESS_QUERY` y
  `show_real_freshness`, separados de la alerta controlada F7. **Estado:**
  cálculo verificado; despliegue y verificación visual `BLOCKED` porque
  `FINSIGHT_DASHBOARD` es propiedad de `R_AUDITOR` y `R_DEV_I2` solo tiene
  `USAGE`. I3 debe publicar el cambio. No se modificó `published_at` ni se
  republicó para ocultar la alerta.

El diagnóstico posterior al PR #30 encontró cero ámbitos visibles para el
rol propietario en los cortes C1/C2. El rol BI sí mostró dos claves físicas
estables en ambos cortes. I2 confirmó su correspondencia con U y V en
el mapeo privado. El paquete de cierre contiene las claves confirmadas.
Sigue pendiente una fuente gobernada que devuelva esas filas al propietario.
Las consultas y QID se registraron en evidencia restringida bajo
`FIN-I3-U2-ACL-` y `FIN-I3-U2-VERIFY-`.

En el reintento de solo lectura con las dos claves observadas, el rol BI
obtuvo K03/K04 dentro de `1e-6` en C1 y C2, para el par y para cada clave
por separado. El detalle por producto concilió en cardinalidad y suma con
el agregado autorizado para los meses 11 y 12 de ambos cortes y claves.
Los seis KPI de la versión anterior, tomados conjuntamente, difirieron
de la referencia ACL en ambos cortes. Para el mismo par de claves, la
consulta devolvió cero filas en C1 y C2 bajo `R_AUDITOR` y una fila por
corte bajo `R_BI_ANALYST`. El resultado se conserva bajo
`FIN-I3-U2-KEYS-`. La prueba posterior `FIN-I3-U2-SOURCE-CHECK` confirmó
que el propietario puede consultar las dos vistas de detalle, con cero filas.
Quedan pendientes la lectura gobernada del propietario, el despliegue del
paquete de cierre y la comprobación de pantalla y CSV en las dos sesiones.

## Activación live del cierre U2

I2 habilitó la lectura gobernada de U+V para `R_AUDITOR`. El 7 de diciembre de
2026 a las 19:52:29 UTC se activó y verificó la revisión `cb5c889` con los tres
viewers acordados. Se respaldaron los dos archivos anteriores y se verificaron
los bytes del código y del JSON recuperados del paquete live.

En `WH_PC4`, con `R_AUDITOR` y roles secundarios desactivados, C1/C2 devolvieron
un agregado por corte y perfil. K03 y K04 coincidieron con el oráculo
independiente dentro de `1e-6` tanto para U+V como para U. El detalle por
producto concilió en número de filas y suma con el agregado mensual en los
meses 11 y 12 de ambos cortes y perfiles. También se confirmaron las dos
publicaciones del mes ordinal 11, cero publicaciones en el mes 10 y la
alerta F7 persistida con 1500 min, umbral de 1440 min, acción y responsable I2.

El primer intento de preflight se detuvo al compilar un alias reservado
en la consulta comparativa del agregado mensual. El reintento con el alias
corregido completó la validación y el despliegue. Las ejecuciones y sus QID
constan en el historial restringido bajo `FIN-I3-U2-LIVE-`.

I2 recibió el aviso para iniciar la sesión restringida. La matriz B5
conserva las verificaciones por perfil y la evidencia de F5.

## Sesión restringida verificada

La sesión restringida de I2 comprobó C1 y C2 en Snowsight sobre `cb5c889`.
Se cotejaron las cuatro capturas de los meses 11–12 y los dos CSV de la
revisión desplegada contra las consultas de Snowflake. El máximo error
absoluto de K03/K04 entre pantalla, CSV, SQL del tablero y oráculo fue
`2.93e-9`, dentro de `1e-6`. El detalle mensual coincidió con el agregado.
Los dos CSV incluyeron la clave gobernada de U y excluyeron V. Las capturas,
CSV y referencias QID se conservan en evidencia restringida
`F6-restricted-cb5c889`.

- **F1:** `PASS` del ámbito U en ambos cortes.
- **F6:** `PASS` del perfil restringido, con control negativo de V.
- **F8:** repetir con I1 en U+V, `period_1`, cohorte 7 y mes ordinal 11. En C1
  registrar la decisión vinculada a M1 y la referencia de persistencia. En C2
  registrar la decisión con M2 V1 y la revisión exploratoria de INDEX_LOW.
  Guardar captura y CSV de cada selección para conciliar los KPI y registrar
  la decisión del participante en B6.

## Sesión completa y decisiones de la revisión gobernada

El participante del perfil completo confirmó su sesión en Snowsight el
7 de diciembre, entre 15:22 y 15:32 PET. En `cb5c889` seleccionó C1 y C2,
`period_1`, cohorte 7 y mes ordinal 11. Los seis KPI reportados concilian
con el SQL del ámbito U+V. K03/K04 también concilian con el oráculo
independiente, dentro de `1e-6`. Los cuatro desgloses por corte y mes
coinciden en filas y sumas con SQL y el agregado mensual. Los resultados
M1 y M2 V1 reportados coinciden con la publicación experimental vigente.

Las cinco capturas y los dos CSV originales de la sesión completa se
cotejaron con los QID del despliegue y los valores reportados por el
participante. Los CSV corresponden a C1/C2, `period_1`, ámbito completo,
cohorte 7 y mes ordinal 11. En ambos archivos, los seis KPI concilian
con SQL, K03/K04 con el oráculo a `1e-6`, y las salidas experimentales
coinciden con la publicación vigente. La sesión restringida conserva sus
cuatro capturas y dos CSV ya verificados.

- **F1 · PASS.** C1 y C2 quedaron conciliados con el oráculo en U y U+V.
- **F6 · PASS.** Las dos identidades completaron la comprobación del tablero
  real. Los artefactos de U acreditan que V quedó excluido del detalle y
  de la exportación.
- **F8 · PASS.** Las decisiones para C1/M1 y C2/M2 se registraron en B6 con
  `cb5c889` y los dos CSV originales quedaron verificados en el expediente.

Para revisión cruzada, contrastar las filas de B5 y B6 con los registros
restringidos `F6-restricted-cb5c889`, `F6-full-F8-cb5c889` y las consultas
etiquetadas `FIN-I3-U2-LIVE-`. Reproducir C1/C2 en Snowsight con las dos
identidades aprobadas y descargar los CSV del mismo filtro.
