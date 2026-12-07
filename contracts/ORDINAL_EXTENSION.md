# Extensión ordinal de G1 — ratificada por I2 e I3

**Ratificada sobre `65facfc` por I3 y por I2.** `COMMON.md` v0.1 conserva intacta su semántica operativa y sus consumidores; la extensión se incorpora como versión compatible en la sección correspondiente. Ninguna huella ya emitida se recalcula.

| Concepto | Ruta con fecha acreditada | Ruta ordinal experimental |
|---|---|---|
| `instant_kind` | `DATE_VERIFIED` si existe evidencia de la fecha de negocio | `ORDINAL_EXPERIMENTAL` |
| Instante de predicción | `prediction_at`: UTC, según v0.1 | `prediction_at`: no aplica; identidad con `axis_version`, `prediction_cohort` y `prediction_month` |
| `prediction_ordinal` | No aplica | Índice derivado para ordenar, nunca clave. En M1, `period + month − 13` |
| `generated_at` | Fecha UTC de generación | Fecha UTC de generación; no acredita disponibilidad histórica |
| Horizonte | Token normalizado de v0.1 | M1: `P1M`, objetivo del mes siguiente de la misma cohorte. M2: `ASSIGN`, asignación descriptiva, no pronóstico |
| Corte | `input_cut` y reglas de v0.1 | `input_cut` identifica un manifiesto versionado; el corte declara eje, cohorte y mes. `cut_ordinal` se deriva y no sustituye esos campos |
| Estado de uso | Según v0.1 y la evidencia | Siempre `EXPERIMENTAL`; no se promueve al puntero vigente de v0.1 |

## Identidad y compatibilidad

- La clave lógica con fecha conserva los campos de v0.1. En la ruta ordinal,
  la clave es `(model_task, model_version, entity_key, axis_version,
  prediction_cohort, prediction_month, horizon)`. La cohorte y el mes son
  enteros, no fechas: `(2, 11)` y `(1, 12)` coinciden en el índice `0`, pero son
  instantes distintos. No se comparan timestamps con números mediante `COALESCE`.
- Para la nueva huella, serializar un objeto tipado, versionado y determinista:
  claves ordenadas, UTF-8, enteros para cohorte y mes, nulos explícitos y sin
  concatenaciones ambiguas. Incluir tarea, modelo, dataset, `instant_kind`,
  identidad del instante, corte, horizonte, `input_hash` y parámetros canónicos
  de scoring. Excluir `generated_at`, `run_id` e intento. No recalcular los
  `operation_id` ya emitidos por v0.1.
- Rechazar un corte ordinal cuyo manifiesto no corresponda al dataset, al eje o
  a la predicción declarada. Un índice coincidente no acredita compatibilidad
  ni disponibilidad. M1 no admite mes 12 como predictor para `P1M`.

### `axis_version` e `input_cut`, consolidados

- **`axis_version`** identifica la definición del eje ordinal, no una fecha. Es
  un valor versionado y determinista que entra en la clave lógica y en la huella
  canónica: dos conjuntos de instantes construidos con reglas distintas no son
  comparables aunque compartan cohortes y meses. Cambiar la definición del eje
  —qué meses cuentan, cómo se ordenan, cuál es el ancla— exige un
  `axis_version` nuevo; no se reescribe el anterior. Un `axis_version` no
  implica disponibilidad histórica ni madurez: eso sigue dependiendo de la
  evidencia del corte.
- **`input_cut`** en la ruta ordinal nombra un **manifiesto versionado y su
  alcance de eje, cohorte y mes**. No es una fecha ni se convierte en una.
  `cut_ordinal` se deriva de los campos anteriores y no los sustituye. Un mismo
  `input_cut` con distinto `axis_version` es un corte distinto; rechazar la
  combinación en lugar de reconciliarla por conveniencia.
- Los resultados ordinales de M1 y de M2 se dirigen al registro experimental y a
  su vista separada. Nunca a la vista de consumo de v0.1: una asignación
  descriptiva no es una predicción operativa vigente.


## M2: asignación descriptiva experimental

- **Grano:** una asignación por entidad, cohorte y mes de asignación para una
  versión de modelo. Mapear `entity_key` sin cambios y `cohort_id` →
  `prediction_cohort`, `relative_month` del fin de ventana →
  `prediction_month`. `prediction_at` es `NULL`; `generated_at` es el UTC
  real de ejecución. El horizonte es `ASSIGN`.
- **Observación:** en el mes `m`, usar `m−2`, `m−1` y `m` consecutivos, de
  la misma entidad y cohorte, para nivel, cambio y dispersión. Versionar la
  regla del ancla y de elegibilidad. Si falta una fila o un valor, excluir y
  contar la ventana; cero observado sí cuenta. No usar etiquetas de abandono
  ni presentar estabilidad entre cohortes como seguimiento individual.
- **Corte:** `dataset_version` e `input_cut` deben coincidir con el manifiesto
  autorizado y contener la cohorte, fase y los tres meses. Incluir la ventana
  en la identidad canónica de la operación, como meses enteros dentro del
  mismo eje; no inferir calendario. Para el recorte inicial de `m1-liab-v1`
  se propone `m2-savings-ordinal-v1`, construcción en cohortes 1–5 y
  validación en 7. La cohorte reservada queda fuera hasta coordinación.
- **Resultado:** `result_kind = SEGMENT`; `result_label` es obligatorio y
  pertenece al catálogo estable de esa versión, `result_num = NULL`.
  `score = NULL` por defecto; si se usa, documentar por versión su significado,
  escala, dirección y límites (p. ej., distancia al centroide, no
  probabilidad). `use_status = EXPERIMENTAL`; no publicar en el puntero v0.1.

## Trazabilidad experimental: registro, puntero y vista

I2 pidió tres piezas y tienen que quedar en el contrato, no en la implementación de cada uno. Los nombres físicos los propone el dueño del esquema (`DEV_I2`); acá se fija qué tienen que garantizar.

- **Registro.** Cada fila experimental conserva `publication_id`, `payload_hash` y `operation_id` de la publicación que la produjo, además de la identidad ordinal (`axis_version`, `prediction_cohort`, `prediction_month`) y su `horizon`, que **depende de la tarea**: `P1M` para M1 (objetivo del mes siguiente de la misma cohorte) y `ASSIGN` para M2 (asignación descriptiva). `ASSIGN` no es un horizonte de M1 y `P1M` no lo es de M2; generalizar cualquiera de los dos a la ruta experimental entera es un error de contrato. `publication_id` y `payload_hash` no se recalculan al leer: son las huellas bajo las que se publicó. `prediction_at` queda `NULL` en esta ruta, y eso obliga a que la columna admita nulos o a que la identidad ordinal viva en su propio objeto; en ningún caso se rellena con una fecha inventada.
- **Puntero.** El alcance experimental usa una fila propia con un valor de alcance distinto de `CONSUMER` y de `CONTROL` (propuesta: `EXPERIMENTAL_ORDINAL`), con el mismo contrato de identidad del puntero: `publication_id` + `operation_id`, `lock_version` y fail-closed si está vacío o ambiguo. El puntero de consumo de v0.1 no se toca.
- **Vista.** Una vista de solo lectura separada (propuesta: `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL`) resuelve por `publication_id` + `operation_id` del puntero experimental, exige `use_status = 'EXPERIMENTAL'` y `instant_kind = 'ORDINAL_EXPERIMENTAL'`, y devuelve cero filas si el puntero está vacío o ambiguo. No expone `prediction_at` como fecha: lo entrega nulo y la identidad va en cohorte y mes.

## No interferencia con el consumo de v0.1

El aislamiento no se afirma, se prueba. La condición de aceptación es una prueba en Snowflake que, con una publicación ordinal experimental vigente:

1. El puntero `CONSUMER` conserva su `publication_id`, `operation_id` y `lock_version` de antes de la publicación experimental.
2. `V_O2_PUBLISHED_OPERATIVE` devuelve exactamente las mismas filas que antes, ni una más ni una menos.
3. La vista experimental devuelve solo la publicación ordinal y no filtra nada hacia el consumo.
4. Publicar y restaurar el puntero `CONSUMER` no altera la fila experimental ni su puntero.

Si cualquiera de las cuatro falla, la extensión no se ratifica. Esto complementa lo que ya exige el contrato: `CONSUMER` filtra `pointer_scope = 'CONSUMER'` y `use_status = 'OPERATIVE'`, y ninguna publicación experimental puede satisfacer ambos.

**Reparto de responsabilidades.** I1 fija el contrato, la identidad ordinal y la regla de huella. I2 implementa el registro, el puntero y la vista en su esquema, y ejecuta la prueba de no interferencia. I3 consume exclusivamente la vista experimental, por separado de v0.1, y verifica que el tablero no muestre ordinales como fechas. Ninguno reimplementa la pieza del otro.

## Nombres físicos ratificados

Verificados contra la implementación de I2 en `2878d05`, no solo contra la propuesta:

| Elemento | Nombre implementado |
|---|---|
| `instant_kind` de la ruta ordinal | `ORDINAL_EXPERIMENTAL` (el default `DATE_VERIFIED` sigue siendo la ruta con fecha) |
| `pointer_scope` del puntero experimental | `EXPERIMENTAL_ORDINAL` |
| Vista de consumo experimental | `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` |
| Historial de publicaciones | `V_O2_PUBLICATION_HISTORY` |
| `prediction_at` en la ruta ordinal | `NULL`; la columna admite nulos y la identidad va en `axis_version`, `prediction_cohort` y `prediction_month` |

`CONSUMER` y `CONTROL` conservan su semántica. Un resultado con `instant_kind = 'ORDINAL_EXPERIMENTAL'` no puede satisfacer el filtro de la vista operativa, que exige `CONSUMER` y `use_status = 'OPERATIVE'`.

## Ratificación

| Integrante | Versión | Cómo se registró |
|---|---|---|
| I3 | `a2540f7` | Confirmación directa de la versión que integra `axis_version`, `input_cut` y los nombres físicos |
| I2 | `65facfc` | Conformidad registrada en GitHub sobre esta propuesta, con los nombres físicos de su esquema |

Ambas conformidades están registradas. Sobre esa base la extensión se incorporó a `COMMON.md` como versión compatible, sin tocar la semántica operativa de v0.1 ni recalcular las huellas ya emitidas.

### Valor canónico de `axis_version`

Las implementaciones no fijan un literal: `axis_version` entra como parámetro. Para este examen se fija el valor **`ordinal-cohort-month/v1`**, que describe el eje que ambas rutas comparten —cohorte ordinal × mes ordinal, 1..12, con el ancla que declare el protocolo—. La diferencia entre M1 y M2 no está en el eje sino en la grilla de fases (`protocol_variant`) y en el `input_cut`.

Ninguna huella ya emitida se recalcula: ni el `config_hash` de M1 (`3d53685a…`) ni el de M2 (`bbd2d792…`) incluyen este campo. Toda operación nueva debe pasar el valor canónico; una implementación que haya emitido una operación nueva con otro valor lo alinea antes de emitir más.

## Estado del acuerdo

**Cumplido.** I2 validó la identidad y el reenvío ordinal en un registro experimental separado, confirmó `publication_id` y `payload_hash` en la fila y el puntero, implementó los nombres físicos de su esquema y la prueba de no interferencia. I3 mantiene el tablero sobre la vista v0.1 y consume la experimental por separado, sin mostrar ordinales como fechas. X0 sigue usando el control sintético de v0.1 y no depende de esta extensión. I1 aportó el contrato y la regla de identidad sin duplicar la implementación de I2.

Con ambas conformidades registradas, la extensión se incorpora a `COMMON.md` como versión compatible, con la semántica operativa de v0.1 intacta y sin recalcular huellas ya emitidas.
