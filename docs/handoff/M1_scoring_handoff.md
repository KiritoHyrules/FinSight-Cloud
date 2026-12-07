# Handoff M1 → I2: scoring con el artefacto congelado

Objetivo: que I2 pueda ejecutar scoring y publicar el resultado **sin reentrenar, sin recalibrar y sin volver a abrir la prueba reservada**. Este documento define el contrato operativo; la implementación del scoring y de la publicación es de I2.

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
- **Ruta ordinal**: compatible con la **extensión ordinal del PR #7**, todavía no ratificada por ambos integrantes. En esa ruta `prediction_at` es `NULL` y la identidad del instante se expresa con `axis_version`, `prediction_cohort` y `prediction_month`.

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

## Guardas que I2 no debe relajar

1. No reentrenar ni recalibrar: los coeficientes están congelados.
2. No puntuar ni publicar `period_9`.
3. No publicar con `use_status = 'OPERATIVE'`. El modelo perdió contra persistencia en validación y en la prueba reservada; publicarlo como operativo sería elegir un resultado peor que su referencia.
4. La referencia de persistencia (`lag0`) tampoco se presenta como modelo operativo acreditado temporalmente: es la referencia de comparación del caso.
5. Si la integridad de una fila falla (`payload_hash` no recompone), no se publica: se audita.

## Proyección mínima para scoring (a coordinar con I2)

**No se otorga `SELECT` directo sobre `M1_FEATURES`.** Un `WHERE` escrito por el consumidor no es una frontera de autorización: la restricción tiene que vivir en el objeto que el consumidor puede leer. La interfaz está en `sql/m1/60_scoring_interface.sql`, en dos vistas `SECURE`, y **se despliega recién cuando I2 confirme la autorización y nombre el rol consumidor**.

**Features.** `V_M1_SCORING_INPUT` expone `ENTITY_KEY`, `COHORT_ID`, `RELATIVE_MONTH`, `SAVINGS_INDEX`, `SEGMENT` y `DATASET_VERSION`, al grano entidad × cohorte × mes. Las cohortes autorizadas están en una lista blanca —1 a 5 con meses 1–11 y cohorte 7 con mes 11—, así que `period_9` es inalcanzable por construcción, no por filtro del consumidor. La vista además falla cerrada si el manifiesto de `m1-liab-v1` no coincide con su hash: cero filas, no datos de otra versión. `SEGMENT` se incluye porque es una función determinista de `SAVINGS_INDEX` disponible al instante de predicción; dejarlo afuera obligaría al consumidor a reimplementar la regla con otra forma.

**Coeficientes.** `V_M1_FROZEN_COEFFICIENTS` expone `CONFIG_HASH`, `MODEL_VERSION`, `CODE_VERSION`, `DATASET_HASH`, `PROTOCOL_VARIANT`, `SLOPE` e `INTERCEPT`. No selecciona «cualquier ajuste con el mismo `config_hash`»: parte de la fila de `M1_FREEZE`, y exige coincidencia de modelo, código y dataset, más la evidencia de la llamada de ajuste que el propio procedimiento de congelación requirió para aceptar el run. Si hubiera ambigüedad devuelve cero filas en lugar de elegir una.

**Qué no se concede**: `M1_LABELS`, `M1_HOLDOUT_REPORTS`, `M1_CALL_EVIDENCE`, `M1_QUALITY` ni el JSON del artefacto. Tampoco se abre `period_9`: la prueba reservada ya se consumió y puntuarla otra vez sería reabrir una selección.

**Reparto**: la vista la despliega I1 como propietario del esquema; I2 autoriza el `SELECT` para el rol que ejecute el scoring; I2 implementa su lado del scoring y de la publicación. Sin esa confirmación, las vistas no se crean.

**Validación previa, sin desplegar.** El cuerpo de `V_M1_SCORING_INPUT` se compiló con `EXPLAIN USING TEXT` y compila. La consulta de `V_M1_FROZEN_COEFFICIENTS` se ejecutó como lectura y devuelve **una sola fila** con `MODEL_VERSION m1-ols-m1-liab-v1-3d53685af1f9-m1-fit-2`, `CODE_VERSION m1-fit-2`, `SLOPE 0.9011248169137838` e `INTERCEPT 0.3252297923311551`. Es la prueba de que no elige otro run con el mismo `config_hash`. No se creó ningún objeto.

## Lo que este handoff no incluye

No incluye una nueva evaluación, ni features nuevas, ni un segundo ajuste. TEST quedó consumido una sola vez y no vuelve a abrirse para selección. Si hace falta una métrica fuera de la ventana reservada, requiere etiquetas maduras acreditadas, que hoy no existen.
