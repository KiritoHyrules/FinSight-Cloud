# m1

I1 · M1/F3. Predicción cuantitativa del índice de ahorro del siguiente paso de negocio.
**Sin entrenamiento definitivo:** el ajuste corre en Snowflake cuando el protocolo quede
ratificado y exista autorización de carga y cómputo.

## Dos regímenes, nunca mezclados

| Protocolo | Qué prueba | Estado hoy |
|---|---|---|
| `ORDINAL_EXPERIMENTAL` | Separación fuera de muestra **de población** entre cohortes ordenadas. No hay fechas de calendario. | Disponible |
| `DATE_VERIFIED` | Lo anterior **más** instantes UTC evidenciados de predicción y disponibilidad de etiqueta. | No acreditable con estas fuentes; el procedimiento lo rechaza con error |

El artefacto declara el régimen que lo produjo y su `use_status`. Ningún camino
desactiva la guarda de madurez: una etiqueta que no es estrictamente posterior al instante
de predicción, o que cae fuera de la extracción, se rechaza y se cuenta.

## Etapas

| Etapa | Implementación |
|---|---|
| Ajuste | `pipeline.fit(...)`. OLS univariado sobre la proyección aprobada, solo TRAIN. Devuelve el `config_hash` congelado y **no lee TEST**. |
| Validación | `pipeline.fit(...)` ya evalúa VALIDATION y reporta cobertura, MAE del modelo y del baseline de persistencia sobre **la misma** población, y detalle por segmento. |
| Prueba reservada | `pipeline.evaluate_holdout(pipeline, rows, freeze_hash)` abre TEST una sola vez y exige el hash congelado. Reutilizarla es un error, no un atajo. |
| Scoring | `score_candidate(...)` proyecta solo las features del manifiesto, en orden (`feature_vector`). Mantiene NULL distinto de cero y no admite rutas ausentes. |

`fit_and_evaluate(...)` es azúcar: sin `freeze_hash` devuelve `holdout = None`.

## Controles obligatorios antes de ajustar

- Claves duplicadas `(entity, step, target_step)` → error, no deduplicación silenciosa.
- Predictor y etiqueta numéricos y finitos; NaN e infinito se rechazan y se cuentan.
- Ausencia ≠ cero: una observación ausente se excluye y se reporta, nunca se imputa a 0.
- Modelo y persistencia evaluados sobre la lista elegible idéntica (`same_population`).

## Ejecución remota

`sql/m1/` contiene el DDL, la construcción separada de features y etiquetas, y el
procedimiento `M1_FIT` con el mismo criterio. `scripts/m1_remote.py` orquesta la carga y el
ajuste: verifica el hash del extracto y **se niega a correr sin una referencia de
autorización de ingesta de I2**.

No convertir el ordinal de negocio en una fecha real. El solapamiento de calendario entre
cohortes se reporta como límite en `docs/informe/02_preparacion_temporal.md`.
