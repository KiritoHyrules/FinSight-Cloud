# Extensión ordinal de G1 — propuesta para I2 e I3

**No ratificada.** `COMMON.md` v0.1 queda intacto. La extensión propone una
representación separada y versionada para resultados experimentales; ningún
consumidor existente tiene que cambiar para seguir leyendo v0.1.

| Concepto | Ruta con fecha acreditada | Ruta ordinal experimental |
|---|---|---|
| `instant_kind` | `DATE_VERIFIED` si existe evidencia de la fecha de negocio | `ORDINAL_EXPERIMENTAL` |
| Instante de predicción | `prediction_at`: UTC, según v0.1 | `prediction_at`: no aplica; identidad con `axis_version`, `prediction_cohort` y `prediction_month` |
| `prediction_ordinal` | No aplica | Índice derivado para ordenar, nunca clave. En M1, `period + month − 13` |
| `generated_at` | Fecha UTC de generación | Fecha UTC de generación; no acredita disponibilidad histórica |
| Horizonte | Token normalizado de v0.1 | `P1M` para M1: un paso dentro de la misma cohorte; el objetivo es el mes siguiente |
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

## Acuerdo mínimo solicitado

**I2:** validar la identidad y el reenvío ordinal en un registro experimental
separado, sin tocar la publicación ni los punteros existentes. **I3:** mantener
el tablero actual sobre la vista v0.1; confirmar que una eventual vista
experimental se consuma por separado y no muestre ordinales como fechas. X0
sigue usando el control sintético de v0.1 y no depende de esta extensión.
