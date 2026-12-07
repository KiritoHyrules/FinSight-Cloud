# 3. Comparación — aporte M1

I1: protocolo congelado antes de prueba, referencia equivalente, versión/ejecución cloud, métricas, tamaño, cobertura, segmento, dos errores y decisión.

**Estado: ejecutado en Snowflake. Decisión experimental registrada antes de abrir la prueba reservada y sostenida después.**

## Protocolo y artefacto

| Elemento | Valor |
|---|---|
| Protocolo | `ORDINAL_EXPERIMENTAL`, variante `ORDINAL_B` |
| Ventanas | TRAIN cohortes 1–5 (m1–m11); VALIDATION cohorte 7 (m11→m12); TEST cohorte 9 (m11→m12) |
| Dataset | `m1-liab-v1`, SHA-256 `81070218…56d1`, 8 876 560 filas |
| Modelo | OLS univariado sobre `SAVINGS_LAG0` |
| Referencia | Persistencia (`lag0`), misma población y misma ventana |
| Criterio congelado | El modelo debe batir estrictamente a persistencia en VALIDATION (MAE) |
| Artifact | `m1-ols-m1-liab-v1-3d53685af1f9-m1-fit-2` |
| `config_hash` | `3d53685af1f9644e34b39f649d0f89dd93e7dcb8e6e04d82f3cc9a22fe726433` |

El artefacto es el ajuste previo, sin reentrenar. La huella de entrada efectiva no quedó registrada durante el ajuste (`m1-fit-2`), así que la congelación la verificó en ese momento y lo declaró: `fit_input_provenance = VERIFIED_AT_FREEZE_ONLY`. No se le atribuye al ajuste anterior un control que no registró.

## Resultados

MAE en la misma población, mismo horizonte y misma ventana para modelo y referencia.

| Fase | Población | n | Modelo | Persistencia | Cobertura |
|---|---|---|---|---|---|
| VALIDATION | todas | 86 194 | 0.310363 | **0.284464** | 1.000000 |
| VALIDATION | POSITIVE_SAVINGS | 83 694 | 0.308819 | **0.291456** | — |
| VALIDATION | ZERO_SAVINGS | 2 500 | 0.362053 | **0.050375** | — |
| TEST (reservada) | todas | 88 047 | 0.335440 | **0.311903** | 0.992582 |
| TEST (reservada) | POSITIVE_SAVINGS | 85 361 | 0.334498 | **0.320023** | 0.992466 |
| TEST (reservada) | ZERO_SAVINGS | 2 686 | 0.365371 | **0.053834** | 0.996291 |

Cobertura TEST: 88 047 de 88 705 candidatos. Los 658 casos sin etiqueta se excluyen y se cuentan; no se imputan.

## Dos errores explicados

1. **Cero observado contra media estimada.** Observado `0.0`, OLS `0.32523`, error `0.32523`; la persistencia acierta con error `0.0`. El modelo predice la media condicional y no puede reproducir un cero exacto.
2. **Salto observado contra la misma media.** Observado `4.6355`, OLS `0.32523`, error `4.31027`; la persistencia, anclada en el valor previo, comete `4.6355`. El modelo recorta los extremos por construcción, y eso simétricamente evita el error grande y castiga el caso típico.

Esos dos comportamientos explican el `ZERO_SAVINGS`: el segmento tiene 2 686 casos y la referencia lo resuelve casi perfecto (`0.0538`) porque el valor previo suele ser cero, mientras el modelo arrastra `0.3654`.

## Decisión

`EXPERIMENTAL_BASELINE_PREFERRED`. Se declaró en VALIDATION y la prueba reservada la confirmó: la persistencia gana en ambas fases y en ambos segmentos, y la brecha relativa se mantiene (9.1 % en VALIDATION, 7.5 % en TEST). Publicar el OLS como modelo operativo sería elegir un resultado peor que su referencia. Queda como artefacto experimental reproducible y como referencia negativa del caso.

## Evidencia

| Etapa | run_id | QID real |
|---|---|---|
| Ajuste (previo) | `480791d8…` | `01c8e79a…` |
| Gate de calidad | — | `01c8e7fc…` |
| Congelación | `480791d8…` | `01c8e7fd…` |
| Prueba reservada (única) | `39b49fbf…` | `01c8e7fe…` |

`M1_HOLDOUT_EVALS` tiene una sola reserva y `M1_HOLDOUT_REPORTS` un solo informe. Entorno: `EXAMEN_G9.DEV_I1`, `WH_PC4` X-Small con `auto_suspend = 60 s`, identidad individual asignada a I1 (detalle en evidencia privada), sin escritura sobre PC3 ni PC4.

Los `run_id` y `QID` se publican truncados a su prefijo de ocho caracteres. Los identificadores completos quedan en la evidencia privada autorizada, que es donde se puede verificar cada ejecución sin exponerlas en el repositorio.

## Límites que se conservan

- No hay fecha calendario: cohorte y mes son ordinales; el instante de negocio no se inventa.
- La madurez de etiqueta no está acreditada por fuente; la ventana ordinal es el supuesto declarado y no se presenta como disponibilidad histórica probada.
- El protocolo separa cohortes, no fechas. La prueba reservada se usó una vez y no se reutiliza para elegir.
