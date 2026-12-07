# Handoff M1 → I2: scoring con el artefacto congelado

Objetivo: que I2 ejecute scoring y publique el resultado **sin reentrenar, sin recalibrar y sin volver a abrir la prueba reservada**. La interfaz descrita acá ya está desplegada, verificada y autorizada: esto es el handoff efectivo, no una propuesta. Este documento define el contrato operativo; la implementación del scoring y de la publicación es de I2.

## Artefacto congelado

| Campo | Valor |
|---|---|
| `model_task` | `M1` |
| `model_version` | `m1-ols-m1-liab-v1-3d53685af1f9-m1-fit-2` |
| `config_hash` | `3d53685af1f9644e34b39f649d0f89dd93e7dcb8e6e04d82f3cc9a22fe726433` |
| `code_version` | `m1-fit-2` |
| `dataset_version` | `m1-liab-v1` |
| `dataset_hash` | `81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1` |
| Coeficientes | `slope = 0.9011248169137838`, `intercept = 0.3252297923311551` |
| Provenance de la entrada | `VERIFIED_AT_FREEZE_ONLY` (el ajuste no registró su huella; se verificó al congelar) |
| Estado de uso | `EXPERIMENTAL` |

Expresión exacta, sin variaciones:

```
result_num = 0.9011248169137838 * SAVINGS_LAG0 + 0.3252297923311551
```

Los coeficientes se leen de `M1_ARTIFACTS` por `config_hash`, no se copian a mano en el pipeline. Si el `config_hash` no coincide, el scoring no corre.

## Entrada

- **Fuente**: `EXAMEN_G9.DEV_I1.M1_FEATURES` (o la proyección autorizada equivalente), columnas `ID`, `PERIOD`, `PREDICTION_MONTH`, `SEGMENT`, `SAVINGS_LAG0`.
- **Población elegible**: entidades con `SAVINGS_LAG0` no nulo en la cohorte y el mes de predicción solicitados. Ausencia de fila o valor nulo no se imputa: se excluye y se cuenta.
- **Ventanas habilitadas**: `BUILD` cohortes 1–5 meses 1–11 y `VALIDATION` cohorte 7 mes 11. `period_9` es la prueba reservada de M1: **no se puntúa**. Hacerlo reabriría una selección ya consumida.
- **Etiquetas**: no se leen. El scoring no toca `M1_LABELS`.
- **Unidad**: índice de ahorro, saldo mensual promedio escalado 0–5. No es moneda ni porcentaje.

## Salida

Una fila por entidad y clave lógica. **La forma de la salida depende de la ruta**, y esto importa para no declarar una compatibilidad que no existe:

- **Ruta con fecha acreditada**: compatible con `COMMON.md` v0.1 tal como está ratificado.
- **Ruta ordinal**: compatible con la **extensión ordinal ratificada e integrada en `main`** (`eec5dce`, PR #7). En esa ruta `prediction_at` es `NULL` y la identidad del instante se expresa con `axis_version`, `prediction_cohort` y `prediction_month`.

Es decir: la salida ordinal **no es directamente compatible con v0.1**. No se puede entregar a un consumidor de v0.1 sin declarar la extensión. Si I2 publica por la ruta de v0.1, solo puede usar la primera; si usa la segunda, el consumidor debe ser el experimental separado.

| Campo | Valor para M1 |
|---|---|
| `model_task` | `M1` |
| `model_version` | el de la tabla de arriba |
| `entity_key` | `ID` del origen, sin transformar |
| `prediction_at` | instante UTC verificado, solo si existe evidencia de la fecha de negocio; si la ruta es ordinal, `NULL` y la identidad va en `axis_version`, `prediction_cohort`, `prediction_month` |
| `horizon` | **`P1M`** — objetivo del mes siguiente de la misma cohorte. No es `ASSIGN`: eso es M2 |
| `input_cut` | corte de entrada declarado para la corrida |
| `dataset_version` | `m1-liab-v1` |
| `generated_at` | UTC real de ejecución; no acredita disponibilidad histórica |
| `result_kind` | `QUANTITATIVE` |
| `result_num` | la expresión de arriba; finito |
| `result_label` | `NULL` |
| `score` | `NULL` |
| `status` | `CANDIDATE` al registrar; `PUBLISHED` solo tras validación de I2 |
| `use_status` | `EXPERIMENTAL` |
| `input_hash` | huella de la entrada efectiva de la corrida |

**Mapeo de columnas de entrada.** `V_M1_SCORING_INPUT.COHORT_ID` → `prediction_cohort`; `V_M1_SCORING_INPUT.RELATIVE_MONTH` → `prediction_month`; `ENTITY_KEY` → `entity_key` sin cambios. `input_cut` en la ruta ordinal no es una fecha: identifica el manifiesto versionado y su alcance de eje, cohorte y mes, y se acompaña de `axis_version`, que versiona la definición del eje y entra en la huella. Un mismo `input_cut` con distinto `axis_version` es un corte distinto: se rechaza, no se reconcilia.

**Clave lógica**: `(model_task, model_version, entity_key, prediction_at, horizon)`. En la ruta ordinal, `(model_task, model_version, entity_key, axis_version, prediction_cohort, prediction_month, horizon)`. Una fila por clave; duplicados bloquean la publicación.

**Huella**: `operation_id` se deriva de tarea, versión de modelo, versión de dataset, corte, instante/horizonte, huella de entrada y parámetros canónicos de scoring; se excluyen `run_id`, hora de ejecución e intento. `payload_hash` cubre la fila publicada. Misma huella no cambia resultados; huella distinta es una operación nueva.

## Consumo autorizado

| Vista | Rol propietario | Consumidores con `SELECT` |
|---|---|---|
| `V_M1_SCORING_INPUT` | `R_BI_ANALYST` | `R_AUDITOR`, `R_DEV_I2` |
| `V_M1_FROZEN_COEFFICIENTS` | `R_BI_ANALYST` | `R_AUDITOR`, `R_DEV_I2` |
| `V_M2_SAVINGS_INPUT_V1` | `R_BI_ANALYST` | `R_AUDITOR`, `R_DEV_I2` |
| `V_M2_SAVINGS_METADATA_V1` | `R_BI_ANALYST` | `R_AUDITOR`, `R_DEV_I2` |
| `V_M2_SAVINGS_INPUT_V2` y su metadata | `R_BI_ANALYST` | `R_AUDITOR`, solo para la evaluación final reservada |

`R_DEV_I2` no tiene acceso a V2, ni a `M1_FEATURES`, ni a staging, etiquetas, métricas internas o resultados reservados. El `USAGE` del esquema `DEV_I1` es de `ACCOUNTADMIN`; si falta para un rol consumidor, lo concede el propietario autorizado, no I1.

## Guardas que I2 no debe relajar

1. No reentrenar ni recalibrar: los coeficientes están congelados.
2. No puntuar ni publicar `period_9`.
3. No publicar con `use_status = 'OPERATIVE'`. El modelo perdió contra persistencia en validación y en la prueba reservada; publicarlo como operativo sería elegir un resultado peor que su referencia.
4. La referencia de persistencia (`lag0`) tampoco se presenta como modelo operativo acreditado temporalmente: es la referencia de comparación del caso.
5. Si la integridad de una fila falla (`payload_hash` no recompone), no se publica: se audita.

## Proyección mínima para scoring (a coordinar con I2)

**No hay `SELECT` directo sobre `M1_FEATURES`.** Un `WHERE` escrito por el consumidor no es una frontera de autorización: la restricción vive en el objeto que el consumidor puede leer. La interfaz está **desplegada y verificada** en `EXAMEN_G9.DEV_I1`, en dos vistas `SECURE`, con la autorización de I2 registrada en Issue #4 y `SELECT` exclusivo otorgado al rol consumidor.

**Features.** `V_M1_SCORING_INPUT` expone `ENTITY_KEY`, `COHORT_ID`, `RELATIVE_MONTH`, `SAVINGS_INDEX`, `SEGMENT` y `DATASET_VERSION`, al grano entidad × cohorte × mes. Las cohortes autorizadas están en una lista blanca —1 a 5 con meses 1–11 y cohorte 7 con mes 11—, así que `period_9` es inalcanzable por construcción, no por filtro del consumidor. La vista además falla cerrada si el manifiesto de `m1-liab-v1` no coincide con su hash: cero filas, no datos de otra versión. `SEGMENT` se incluye porque es una función determinista de `SAVINGS_INDEX` disponible al instante de predicción; dejarlo afuera obligaría al consumidor a reimplementar la regla con otra forma.

**Coeficientes.** `V_M1_FROZEN_COEFFICIENTS` expone `CONFIG_HASH`, `MODEL_VERSION`, `CODE_VERSION`, `DATASET_HASH`, `PROTOCOL_VARIANT`, `SLOPE` e `INTERCEPT`. No selecciona «cualquier ajuste con el mismo `config_hash`»: parte de la fila de `M1_FREEZE`, y exige coincidencia de modelo, código y dataset, más la evidencia de la llamada de ajuste que el propio procedimiento de congelación requirió para aceptar el run. Si hubiera ambigüedad devuelve cero filas en lugar de elegir una.

**Qué no se concede**: `M1_LABELS`, `M1_HOLDOUT_REPORTS`, `M1_CALL_EVIDENCE`, `M1_QUALITY` ni el JSON del artefacto. Tampoco se abre `period_9`: la prueba reservada ya se consumió y puntuarla otra vez sería reabrir una selección.

**Reparto**: la vista la desplegó I1 como propietario del esquema; I2 autorizó el `SELECT` para el rol que ejecuta el scoring y lo implementa de su lado, junto con la publicación. Las vistas existen y están en uso; no se crean de nuevo.

**Verificación en cloud, ya ejecutada.** Estructura de 6 columnas en el orden previsto, `IS_SECURE = YES` en ambas vistas, cohortes 1–5 con 861 443 / 873 976 / 890 562 / 910 298 / 915 243 filas y cohorte 7 mes 11 con 86 516, `DUPLICATE_KEYS = 0`, `NULL_VALUES = 0`, `OUT_OF_SCOPE_ROWS = 0`, y `V_M1_FROZEN_COEFFICIENTS` devolviendo **una sola fila** con `m1-fit-2`, `slope 0.9011248169137838` e `intercept 0.3252297923311551`. La auditoría de grants muestra solo el `SELECT` del rol consumidor y el `OWNERSHIP` del propietario. Los identificadores completos de ejecución están en evidencia privada.

## Lo que este handoff no incluye

No incluye una nueva evaluación, ni features nuevas, ni un segundo ajuste. TEST quedó consumido una sola vez y no vuelve a abrirse para selección. Si hace falta una métrica fuera de la ventana reservada, requiere etiquetas maduras acreditadas, que hoy no existen.
