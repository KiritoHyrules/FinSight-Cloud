# A1 · Monitoreo mínimo del flujo de publicación

Sin infraestructura nueva: todo se calcula con consultas de solo lectura sobre objetos que ya existen en `DEV_I1` (elegibilidad) y `DEV_I2` (publicación y punteros). No se crean tareas, alertas ni servicios.

## Escenario de aceptación de F7: alerta de cobertura

Es el escenario principal, porque el resto de las métricas son guardas de integridad y esta es la única que detecta una degradación real del flujo.

**Definición.** Cobertura de la publicación = filas publicadas vigentes ÷ población elegible de la misma tarea, corte y horizonte.

**El denominador es independiente de lo publicado.** Se cuenta desde la fuente, nunca desde la tabla de publicación:

- **M1**: entidades con `SAVINGS_LAG0` no nulo en la cohorte y el mes de predicción de la corrida, proyectadas desde `M1_FEATURES` (o la vista de elegibilidad autorizada). Es el mismo criterio que usó el ajuste, así que el denominador no puede crecer porque el pipeline publique más filas.
- **M2**: entidades con los tres meses consecutivos observados de la ventana, contadas desde `V_M2_SAVINGS_INPUT_V1`. El denominador sale de la interfaz de ahorro, no de la publicación.

Si el denominador saliera de la tabla publicada, la métrica sería siempre 1,0 y no detectaría nada. Esa es la razón de la separación.

| Umbral | Justificación | Responsable | Acción |
|---|---|---|---|
| ≥ 0,95 | La cobertura observada fue 0,992582 en la prueba reservada de M1 y 1,0 en validación. Por debajo de 0,95 la causa es cambio de población, de ACL o de ventana, no una degradación del modelo | I2 (publicación) | Bloquear la promoción, conservar el puntero anterior y reportar la diferencia por cohorte. No se publica parcial: se publica completo o no se publica |

**Demostración (I3).** Una consulta que devuelva la violación y una selección que la muestre alcanzan para F7. No hace falta un servicio nuevo ni una tarea programada.

## Antigüedad: dos cosas distintas

No son la misma y no se sustituyen.

| Métrica | Qué mide | Umbral | Acción |
|---|---|---|---|
| **Antigüedad de publicación** | horas desde `published_at` de la publicación vigente | ≤ 24 h | Marcar la publicación como añeja en el tablero; el descriptivo sigue visible |
| **Antigüedad real de los datos** | horas desde el corte de origen (`observed_at` del puntero de continuidad o el registro del manifiesto del dataset), **no** desde `published_at` | ≤ 24 h, o la que declare el corte | Mostrar «Predicción no disponible por antigüedad de datos» aunque la publicación sea reciente |

Un `published_at` nuevo **no** acredita datos recientes: republicar el mismo corte actualiza la primera métrica y deja la segunda igual. Presentar lo segundo como lo primero sería el error clásico de frescura, y el tablero no debe cometerlo.

En el corte ordinal (`axis_version='ordinal-cohort-month/v1'`, `prediction_cohort`, `prediction_month`, `prediction_at=NULL`) la **antigüedad real del dato de origen se declara `no disponible`**: el contrato abstrae las fechas calendario y no permite calcularla. La frescura de publicación y de evaluación se normaliza a `TIMESTAMP_NTZ` en UTC antes de cualquier `DATEDIFF`, de modo que el reloj operativo de auditoría no se confunde con el eje ordinal (`cohort`, `month`).

## Acceso: denegado no es indebido

| Concepto | Qué es | Cómo se mide | Qué implica |
|---|---|---|---|
| Acceso **denegado** | un perfil intentó leer fuera de su ámbito y recibió cero filas o un error de autorización | conteo de intentos en `O2_OPERATION_AUDIT` | Es el control funcionando. Se registra como evidencia de que el ACL actúa; **no** es un incidente ni una filtración |
| Acceso **indebido efectivo** | filas que un perfil no autorizado efectivamente obtuvo | verificación explícita: la vista devuelve cero filas para el perfil restringido sobre el segmento reservado | Un solo caso es incidente de seguridad: revocar, revisar ACL y registrar en evidencia privada |

El umbral del acceso indebido efectivo es **cero**, y se verifica con una prueba, no con un conteo de intentos. Un intento rechazado nunca se presenta como filtración; una métrica de intentos tampoco prueba que el aislamiento funcione.

## Guardas de integridad (no son desempeño)

| Métrica | Umbral | Responsable | Acción |
|---|---|---|---|
| `payload_hash` que no recompone + claves lógicas duplicadas | = 0 | I1 (contrato) / I2 (ejecución) | Retirar del puntero y auditar |
| `result_num` nulo en `QUANTITATIVE`; `result_label` vacío en `CLASS`/`SEGMENT` | = 0 | I1 | Bloquear la publicación |

## Lo que A1 no mide

No mide el MAE de M1 fuera de la ventana reservada. No hay etiquetas maduras acreditadas después de esa ventana, así que monitorear desempeño sería inventar evidencia. M1 quedó `EXPERIMENTAL_BASELINE_PREFERRED`; se monitorea el flujo que publica, que es lo que se puede probar hoy.

## Definición única y evidencia de implementación

Este documento es el **contrato canónico** de A1. Los criterios no se reducen: cobertura con denominador independiente de lo publicado, antigüedad de publicación **y** antigüedad real de los datos como métricas distintas, integridad, tipo de resultado y acceso indebido efectivo.

`docs/evidencias/A1_A2_monitoreo_I2.md` es la **evidencia de implementación** de I2, no un contrato paralelo. Donde la implementación todavía no cubre un criterio, se registra como pendiente y no se compensa bajando el criterio. Estado a esta fecha:

| Criterio del contrato | Implementación | Estado |
|---|---|---|
| Cobertura con denominador independiente | 84 220 / 88 113 en la corrida real | cumplido |
| Antigüedad de publicación | `published_at` contra el instante de consulta; revalidada el 2026-12-12 | cumplido; la marca `07/12 08:24:38` supera `1 440 min` al `12/12` bajo la zona de Los Ángeles (breach actual, sin refrescar `published_at`) |
| Antigüedad real de los datos | no disponible para el corte ordinal; declarado como limitación | pendiente por diseño, no por omisión |
| Integridad: `payload_hash` recomputado y duplicados | duplicados verificados; recomposición `170 736` filas / `0` mismatches / control negativo PASS; guarda previa implementada, probada en aislamiento y desplegada (2026-12-12/13) | **cumplido** |
| Tipo de resultado | revisto en el manifiesto | cumplido |
| Acceso indebido efectivo | verificación por rol en las vistas | parcial hasta la comprobación de I3 |

Mientras una fila diga «parcial» o «pendiente», A1 no se declara completo. Tras R4/T1, hash, reloj y guarda previa quedan cumplidos; la única brecha es la verificación visual del T2 en el tablero desplegado, bloqueada porque la app es propiedad de `R_AUDITOR` y `R_DEV_I2` solo tiene `USAGE`.
