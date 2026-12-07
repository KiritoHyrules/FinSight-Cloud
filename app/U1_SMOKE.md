# Smoke G0/U1 en Snowflake

**Estado inicial I3:** acceso de lectura a GitHub verificado por fetch. I2 autorizó el smoke puntual en el espacio propio de I3 y ofreció su sesión como segundo visitante. La autenticación individual sigue pendiente; el intento de conexión no verificó el contexto de I3. Los valores de esta prueba son esperados de un control sintético.

## Preparación y ejecución

1. I2 confirma saldo gratuito, vigencia hasta el 14/12, facturación inactiva, límite acordado y warehouse existente XSMALL con auto-suspend. I2 indica el espacio propio de I3, los roles, la lectura autorizada de la baseline y la zona de evidencia. Para G0 usar la conexión individual para ejecutar la inspección de contexto de sql/g0_context.sql. Tras la autorización de cómputo, validar los conteos de baseline con el objeto confirmado por I2 y ejecutar el ciclo CREATE/INSERT/SELECT/DROP de una tabla nueva de control en el espacio propio. I2 autoriza un objeto protegido de control para verificar aislamiento sin operar sobre recursos heredados.
2. En Snowsight, crear una app nueva exclusivamente de warehouse runtime en el esquema autorizado para I3 y usar el warehouse aprobado. El rol propietario necesita los permisos mínimos de creación y uso del entorno. Usar app/u1_smoke.py como archivo de entrada. En la copia privada, completar AUTHORIZED_USER y RESTRICTED_USER con los nombres exactos de dos usuarios humanos distintos. Confirmar runtime, Streamlit con st.user y Snowpark en el gestor de paquetes. Guardar versiones efectivas.
3. I2 o su delegado concede acceso a la app y a sus contenedores según el runtime, con los roles autorizados. Abrir el enlace de solo visualización en dos sesiones autenticadas independientes, una por persona. La identidad restringida debe poder abrir la app para que la prueba verifique el control interno. Registrar el contexto efectivo de cada sesión y el rol de ejecución de la consulta desde el historial autorizado.
4. Probar en orden completo, restringido y completo nuevamente. Seleccionar Todos y Reservado, comprobar detalle, total y CSV. Con el filtro Compartido, ambos deben ver solo 7. Guardar el primer fallo y los reintentos. Confirmar que el warehouse queda suspendido al finalizar; coordinar con I2 si sigue activo. Si falta la identidad de visitante, hay errores o se filtran filas, detener la integración de datos reales.

| Perfil | Todos | Reservado |
| --- | --- | --- |
| Completo | Compartido 7 y Reservado 13. Total 20. CSV con dos filas. | Reservado 13. Total 13. CSV con una fila. |
| Restringido | Compartido 7. Total 7. CSV con una fila. | Sin filas, total ni descarga. |

La app consulta con los derechos del propietario. El perfil se resuelve con st.user.user_name del visitante y los parámetros a SQL salen de ese perfil en el servidor. El filtro de ámbito precede a la agrupación y el total y el CSV se derivan de las mismas filas autorizadas. Identidad ausente o desconocida produce denegación antes de consultar. La estrategia del tablero final requiere validación propia con vistas publicadas y perfiles reales. Fuentes oficiales [identidad del visitante](https://docs.snowflake.com/en/developer-guide/streamlit/app-development/personalization) y [derechos del propietario](https://docs.snowflake.com/en/developer-guide/streamlit/object-management/security).

## Handoff G0/U1

I3, rama feat/U1-cloud-smoke. Registrar SHA y PR del cambio, versión desplegada, fecha, runtime, entorno, identidad, esperado y observado por filtro, QID o registro real, primer fallo, reintentos, consumo y aprobación de I2. El SQL se identifica en el historial por el comentario FinSight U1: control sintético. Guardar el detalle en la zona privada autorizada. G0/U1 sigue BLOCKED en cloud hasta ejecutar el control y revisar ambas sesiones. X0 verifica la interfaz ratificada con su propia corrida. F6 requiere comprobar el tablero real más adelante. Revisión cruzada pendiente.
