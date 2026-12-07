# m1

I1 · M1/F3. Predicción cuantitativa del índice de ahorro del siguiente paso de negocio.

**Ejecutado el 2026‑12‑07** en `EXAMEN_G9.DEV_I1` con la autorización
`GH-ISSUE-4 / AUTH-I2-DEV_I1-20261206`. El ajuste corrió sobre `ORDINAL_B` y el criterio
declarado de antemano **no se cumplió**: MAE 0.31036 del modelo contra 0.28446 de
persistencia en VALIDATION. El artefacto queda `EXPERIMENTAL_BASELINE_PREFERRED`, sin
congelar y con la prueba reservada sellada. El resultado completo está en
`docs/informe/02_preparacion_temporal.md` §2.14.

## Dos regímenes, nunca mezclados

| Protocolo | Qué prueba | Estado hoy |
|---|---|---|
| `ORDINAL_EXPERIMENTAL` | Separación fuera de muestra **de población** entre cohortes ordenadas. No hay fechas de calendario. | Disponible |
| `DATE_VERIFIED` | Lo anterior **más** instantes UTC evidenciados de predicción y disponibilidad de etiqueta. | No acreditable con estas fuentes; el procedimiento lo rechaza con error |

Dentro de `ORDINAL_EXPERIMENTAL` hay dos variantes, definidas en `protocols.py` y medidas
en `docs/informe/02_preparacion_temporal.md` §2.4.1:

| Variante | TRAIN | VALIDATION | TEST | Recomendada |
|---|---|---|---|---|
| `ORDINAL_A` | period_1…6, m1‑11 | period_7…8 | period_9 | No |
| `ORDINAL_B` | period_1…5, m1‑11 | period_7, m11→m12 | period_9, m11→m12 | **Sí** |

B es más chica pero es la única estrictamente hacia adelante: cada fase empieza después de
la última etiqueta de la anterior (+1 en ambos bordes). En A, 10 de 11 instantes de
validación y de prueba quedan antes de donde termina el entrenamiento.

Ninguna variante desactiva la guarda de madurez: una etiqueta que no es estrictamente
posterior al instante de predicción, o que cae fuera de la extracción, se rechaza y se
cuenta.

## Etapas

| Etapa | Implementación |
|---|---|
| Ajuste | `pipeline.fit(...)`. OLS univariado sobre la proyección aprobada, solo TRAIN. Devuelve el `config_hash` congelado y **no lee TEST**. |
| Validación | `pipeline.fit(...)` ya evalúa VALIDATION, reporta cobertura, MAE del modelo y del baseline de persistencia sobre **la misma** población, y detalle por segmento. |
| Prueba reservada | `pipeline.evaluate_holdout(pipeline, rows, freeze_hash)` abre TEST una sola vez y exige el hash congelado. |
| Reproducción de auditoría | `pipeline.reproduce_holdout(pipeline, rows, freeze_hash, audit_id)` repite la puntuación sin reajustar, con identificador obligatorio. |
| Scoring | `score_candidate(...)` proyecta solo las features del manifiesto, en orden (`feature_vector`). Mantiene NULL distinto de cero y no admite rutas ausentes. |

## Selección por cohorte, no por instante

El instante ordinal (`period + month − 13`) **aliasa**: cohorte 2 mes 11 y cohorte 1 mes 12
caen en el mismo índice. Seleccionar por instante mezclaría cohortes. Por eso las ventanas
llevan `periods` y `months` explícitos y `Window.contains` los usa; hay una prueba de
regresión que demuestra que la selección por instante sí poolería una cohorte ajena.

## Controles obligatorios antes de ajustar

- Claves duplicadas `(entity, step, target_step)` → error, no deduplicación silenciosa.
- Predictor y etiqueta numéricos y finitos; NaN e infinito se rechazan y se cuentan.
- Ausencia ≠ cero: una observación ausente se excluye y se reporta, nunca se imputa a 0.
- Modelo y persistencia evaluados sobre la lista elegible idéntica (`same_population`).
- Criterio de aceptación declarado **antes** del holdout (`ACCEPTANCE`): el modelo debe
  batir estrictamente a persistencia en VALIDATION, o se reporta
  `EXPERIMENTAL_BASELINE_PREFERRED` sin reajustar contra TEST.

## Ejecución remota

`sql/m1/` contiene bootstrap idempotente, ingesta verificada, construcción separada de
features y etiquetas, puerta de calidad ejecutable, ajuste, freeze y holdout como
operaciones distintas. `scripts/m1_remote.py` orquesta en ese orden, verifica el hash del
extracto y **se niega a correr sin una referencia de autorización de ingesta de I2**.

`scripts/m1_x0_control.py` produce la fila de control X0 contra la interfaz de `COMMON.md`,
sin almacén ni credenciales.

No convertir el ordinal de negocio en una fecha real. El solapamiento de calendario entre
cohortes se reporta como límite en `docs/informe/02_preparacion_temporal.md`.
