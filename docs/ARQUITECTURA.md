# Arquitectura de la solución

Este documento describe la arquitectura **implementada y verificada**, y separa explícitamente lo que todavía está en revisión. No presenta el diagrama colaborativo como arquitectura desplegada.

## Identidades, zonas y cómputo

| Elemento | Valor verificado |
|---|---|
| Identidad I1 | `ADOLFO_CANALES`, rol `R_BI_ANALYST` |
| Esquema I1 | `EXAMEN_G9.DEV_I1` (propiedad del esquema: `ACCOUNTADMIN`; I1 tiene `USAGE` y `CREATE VIEW/TABLE`) |
| Esquema I2 | `EXAMEN_G9.DEV_I2` |
| Esquema I3 | `EXAMEN_G9.DEV_I3`; rol consumidor `R_AUDITOR` |
| Cómputo | `WH_PC4`, X-Small, `auto_suspend = 60s`, `S/ 0` facturado |
| Herencia | `PC3_G9`, `PC3_E`, `PC4_G9_R20261206T160021`: solo lectura, sin escritura ni limpieza |

Ningún objeto nuevo vive fuera de `EXAMEN_G9`. No hay servicios adicionales: todo el cómputo es SQL, procedimientos Python de Snowpark y un Streamlit in Snowflake ya existente para U1.

## Cadena 1 — descriptiva (fuente → KPI → decisión)

```
liabilities.csv (Kaggle v1, ODbL)
  → extracto medido y manifiesto (SHA-256 81070218…, 8 876 560 filas)
  → @M1_STG_SAVINGS_STAGE → M1_STG_SAVINGS (grano ID × period × month)
  → M1_FEATURES (predictores)  ‖  M1_LABELS (etiquetas, físicamente separadas)
  → M1_QUALITY / M1_GATE_PASSES (gate-2, 0 fallas)
  → M1_METRICS → B3 · docs/informe/03_comparacion_m1.md
```

Puntos que la arquitectura garantiza: las etiquetas no son alcanzables desde el scoring; el manifiesto y la huella de contenido se comparan contra la tabla viva; la ausencia, el cero y el negativo son estados distintos.

## Cadena 2 — predictiva (entrada → artefacto → publicación → consumo)

```
M1_FIT_INPUT (excluye TEST por construcción)
  → M1_FIT (OLS sobre SAVINGS_LAG0)
  → M1_ARTIFACTS (config_hash 3d53685a…, slope/intercept, código m1-fit-2)
  → M1_FREEZE (snapshot + provenance VERIFIED_AT_FREEZE_ONLY)
  → M1_EVALUATE_HOLDOUT (una sola vez; reserva serializada)
  → M1_RUNS · M1_METRICS · M1_HOLDOUT_REPORTS (evidencia privada)
  → [I2] O2_SCORING_CANDIDATE → O2_SCORING_PUBLISHED → O2_PREDICTIVE_POINTER
  → V_O2_PUBLISHED_OPERATIVE → tablero
```

La flecha de I2 está **en revisión**, no integrada: el procedimiento y las vistas existen en su rama, y su aceptación depende de las brechas de restauración gobernada, publicación multi-entidad y ruta ordinal que registré en PR #5.

## Cadena 3 — interfaz M2 (integrada en `main`)

```
M1_STG_SAVINGS ──┐
M1_MANIFEST ─────┴→ V_M2_SAVINGS_METADATA_V1 (versión, corte, fase, población esperada)
                    V_M2_SAVINGS_INPUT_V1 (entity_key, cohort_id, relative_month, savings_index)
                 → [I3] ventana de tres meses → segmentación ordinal (ASSIGN)
```

Ambas vistas son `SECURE`, resuelven por manifiesto y fallan cerradas si el hash no coincide. `period_9` (TEST reservado de M1) queda fuera; su apertura exige `m2-savings-ordinal-v2` y autorización explícita.

## Límites de permisos, verificados

| Frontera | Estado |
|---|---|
| I3 → datos de M2 | `SELECT` en las dos vistas de `DEV_I1` (otorgado); `USAGE` de esquema pendiente de I2 |
| I3 → internos de I1 | sin acceso a `M1_STG_SAVINGS`, `M1_LABELS`, `M1_METRICS`, `M1_HOLDOUT_REPORTS` ni evidencia |
| I1 → escritura | solo `DEV_I1`; cero escritura en `DEV_I2`, `DEV_I3`, `PC3`, `PC4` |
| Consumo → fixtures | el alcance `CONTROL` tiene vista propia; el consumo filtra `CONSUMER` |

## Qué falta para que la arquitectura esté completa

1. **Publicación y consumo extremo a extremo** (I2): cerrar las brechas de PR #5 y demostrar la prueba de no interferencia de la ruta ordinal.
2. **X0**: corrida de control con `run_id` propio de I2.
3. **Tablero** (I3): F6/F8 sobre la vista publicada, con dos perfiles.
4. **Alerta de F7**: la definición existe; falta la demostración.
5. **Acceso efectivo de I3**: depende del `USAGE` de esquema.

Este documento no inventa nombres físicos que no existan ni presenta como desplegado lo que sigue en rama.
