# O2 · aceptación de publicación (I2)

Evidencia sanitizada de la tarjeta O2/P1/X0. Identidades funcionales `I1`, `I2` e `I3`;
entorno `EXAMEN_G9.DEV_I2` sobre `WH_PC4` (X-Small, `auto_suspend=60 s`). Sin datos reales,
sin credenciales y sin account locators. Los QID completos y las salidas íntegras se
conservan en el registro privado `.private/o2/RESUMEN_QIDS.md`; aquí los QID se citan con
prefijo de ocho caracteres. Los `publication_id` de control/publicación son UUID de objetos
gobernados (sin datos personales) y se documentan completos en la reconciliación de §8.

## 1. Revisión del PR #3 (`HEAD e7c9687`) — óptica I2

Revisión sin modificar el PR #3 (`git fetch origin pull/3/head:pr-3-check`; rama eliminada
al terminar).

| Criterio | Veredicto | Observación |
|---|---|---|
| Freeze y apertura única de la prueba reservada | Consistente | `M1_FREEZE_CONFIG` exige un único freeze por `dataset_version`, bloquea si TEST ya se usó y liga la identidad ejecutora; `M1_EVALUATE_HOLDOUT` reserva antes de leer TEST, rechaza una segunda selección y solo admite reproducción de auditoría con identificador. La segunda selección se probó localmente (`PARTIAL` en B5), no se reejecutó en cloud para no consumir otra apertura. |
| IDs largos en docs públicos | Cumple para referencias de ejecución | `run_id`/QID se publican truncados a ocho caracteres (`…`). Los hashes de contenido (`config_hash`, `dataset_hash`) siguen completos en el handoff porque son huellas de integridad, no IDs de ejecución. |
| UUID sintético en `tests/test_m1_remote.py` | Cumple | Usa `11111111-2222-3333-4444-555555555555`, no un identificador real. |
| Nombres reales / correspondencia persona-rol | Cumple | `AGENTS.md` y documentos públicos usan solo `I1`/`I2`/`I3` y roles funcionales; no hay nombres personales ni mapeo persona-rol. |
| Contrato de salida M1 vs interfaz O2 | Compatible | El handoff fija `model_task`, `entity_key`, `horizon='P1M'`, `result_kind='QUANTITATIVE'`, `use_status='EXPERIMENTAL'`, `prediction_at=NULL` en la ruta ordinal y el mapeo `COHORT_ID→prediction_cohort`, `RELATIVE_MONTH→prediction_month`; encaja con `O2_REGISTER_CANDIDATE`. |

**Veredicto:** aprobado con observaciones menores no bloqueantes (los hashes de contenido
no se truncan, por diseño; el handoff aún describe la extensión ordinal como «no
ratificada», texto que quedó desactualizado respecto de `contracts/ORDINAL_EXTENSION.md`).

## 2. PR #5 · publicación base

Integrado en `main` (`ab42519`) como componente parcial de P1. No se declaran F4/F5/F9 ni
la coexistencia M1/M2 como cerradas por ese PR; esta evidencia cubre la extensión de
coexistencia.

## 3. Coexistencia M1 + M2 bajo `EXPERIMENTAL_ORDINAL`

El puntero experimental se identifica por `(pointer_scope='EXPERIMENTAL_ORDINAL',
model_task)`: la publicación de una tarea mueve solo su fila. `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL`
(alias `V_O2_EXPERIMENTAL_PUBLISHED`) resuelve por `model_task` + `publication_id` y exige
`axis_version='ordinal-cohort-month/v1'`.

Prueba `09_prueba_integracion_m1_m2_experimental.sql` (datos sintéticos `EXP-COEX-TEST`,
limpiados al final):

| Verificación | Esperado | Observado | Estado | QID |
|---|---|---|---|---|
| Coexistencia tras publicar M1-A y M2-A | 1 fila M1 + 2 filas M2, 2 tareas, axis canónico | total=3, tareas=2, axis=3, `prediction_at NULL`=3, CONTROL=0, OPERATIVE=0 | `PASS` | `01c8e9d1…` |
| Nueva versión M1-B | M1-B vigente; M2 y su `lock_version` intactos | M1-B=1, M1-A=0, M2=2 | `PASS` | `01c8e9d1…` |
| Restauración por modelo (M1 B→A) | M1-A restaurado; M2 vigente; auditoría `RESTORED` | M1-A=1, M1-B=0, M2=2, auditoría previa/nueva correcta | `PASS` | `01c8e9d2…` |
| M2 en CONTROL/CONSUMER | bloqueado, sin publicar | 0 publicaciones, auditoría `PUBLISH_BLOCKED` | `PASS` | `01c8e9d2…` |
| Aislamiento CONTROL/CONSUMER | puntero y `lock_version` sin cambios | sin cambios | `PASS` | `01c8e9d2…` |
| Estado final | prueba limpia; punteros M1/M2 `GOVERNED_EMPTY` | 0 publicados/candidatos; ambos `GOVERNED_EMPTY` | `PASS` | `01c8e9d2…` |

Despliegue asociado (QIDs de creación): `O2_CANONICAL_AXIS_VERSION` `01c8e9ce…`;
`O2_REGISTER_CANDIDATE` `01c8e9ce…`; `O2_PUBLISH_CANDIDATE` `01c8e9cf…`;
`O2_PUBLISH_PUBLICATION` `01c8e9cf…`; `O2_RESTORE_PUBLICATION` `01c8e9cf…`;
`V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` `01c8e9cf…`; siembra de punteros M1/M2 `01c8e9cf…`.

## 4. X0 vigente en CONTROL (intacto)

Tras la coexistencia y sin reiniciar X0:

| Dato | Valor |
|---|---|
| `run_id` | `RUN-X0-CONTROL-I3-20261207` |
| `operation_id` | `op-321d7bd6…` |
| `publication_id` | `14724a1a…` |
| Puntero CONTROL | `GOVERNED_PUBLICATION`, `lock_version=1` |
| `V_O2_PUBLISHED_CONTROL` | 1 fila |
| `V_O2_PUBLISHED_OPERATIVE` | 0 filas |
| `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` | 0 filas |
| Punteros `EXPERIMENTAL_ORDINAL` | 2 filas `GOVERNED_EMPTY` (M1/M2) |
| Puntero `CONSUMER` | `GOVERNED_EMPTY`, `lock_version=0` |

Verificación final `PASS` · QID `01c8e9d4…`.

## 5. Grants mínimos re-aplicados

- `GRANT SELECT ON VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL TO ROLE R_AUDITOR` ·
  QID `01c8e9d4…`.
- `GRANT SELECT ON VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL TO ROLE R_AUDITOR` ·
  QID `01c8e9d4…`.

No se otorgó acceso a candidatos ni a tablas internas. El `USAGE` de esquema para el rol
consumidor, si hiciera falta, corresponde coordinarlo con I2/I3 fuera de esta evidencia.

## 6. Reproducción

```text
sql/publicacion/01_objetos_base.sql
sql/publicacion/02_funciones_idempotencia.sql
sql/publicacion/03_procedimiento_registro_candidato.sql
sql/publicacion/04_procedimiento_publicacion.sql
sql/publicacion/05_vistas_consumo.sql
sql/publicacion/06_fixtures_y_punteros.sql
sql/publicacion/pruebas/09_prueba_integracion_m1_m2_experimental.sql
sql/publicacion/10_publicacion_real_experimental_m1_m2.sql
```

Los QID completos, `publication_id` y salidas íntegras quedan en el registro privado
autorizado (`.private/o2/RESUMEN_QIDS.md`). No se enviaron consultas después de la
verificación final para permitir la suspensión de `WH_PC4`.

## 7. Publicación real M1 + M2 V1 en `EXPERIMENTAL_ORDINAL` (2026-12-07)

Corrida real con la identidad individual de I2 (`R_DEV_I2`) / `WH_PC4` / `EXAMEN_G9.DEV_I2`.
No se consultaron `V2`, `period_9`, `PC3`, `PC4`, `PC4_G9_R20261206T160021` ni
`DEV_I3`. Script reproducible: `sql/publicacion/10_publicacion_real_experimental_m1_m2.sql`.
No se usó `Start-Sleep`.

### Acceso efectivo a `DEV_I1`

| Vista | Verificación | Resultado |
|---|---|---|
| `V_M1_SCORING_INPUT` | `SELECT` sobre cohorte 7 / mes 11 / `m1-liab-v1` | 86 516 filas, 86 516 entidades |
| `V_M1_FROZEN_COEFFICIENTS` | `SELECT` de metadatos y coeficientes | 1 fila, `slope=0.9011248169137838`, `intercept=0.3252297923311551` |
| `V_M2_SAVINGS_INPUT_V1` | `SELECT` sobre cohorte 7 / meses 9–11 | 257 193 filas; 84 220 elegibles tras la ventana consecutiva |
| `V_M2_SAVINGS_METADATA_V1` | `SELECT` de metadatos | 6 filas (acceso ya otorgado) |

QIDs de acceso: `01c8ea12…` (contexto y conteos).

### Artefactos publicados

| Tarea | `run_id` | `publication_id` | `operation_id` | `input_hash` | `config_hash` | `model_version` |
|---|---|---|---|---|---|---|
| M1 | `RUN-M1-REAL-EXPORD-20261207` | `75cb6f85…` | `op-e78d9538…` | `1400263c625c6907a71db7b81a94808f0d1d9b84ec25669073d963f1786deec1` | `3d53685af1f9644e34b39f649d0f89dd93e7dcb8e6e04d82f3cc9a22fe726433` | `m1-ols-m1-liab-v1-3d53685af1f9-m1-fit-2` |
| M2 V1 | `RUN-M2-REAL-EXPORD-20261207` | `0d08fa8b…` | `op-7eb191bb…` | `f46028c43dd758088b38c536d211dc22d7910712366bb2da8b38543e56c4fc4f` | `bbd2d79298cd1b7a3a6e39523ac80d95c11f87be241c762e8b5938dab3fc198a` | `m2-savings-segmentation-v1` |

Metadatos comunes: `dataset_version='m1-liab-v1'`, `axis_version='ordinal-cohort-month/v1'`,
`prediction_cohort=7`, `prediction_month=11`, `instant_kind='ORDINAL_EXPERIMENTAL'`,
`prediction_at NULL`, `status='PUBLISHED'`, `use_status='EXPERIMENTAL'`.
M1: `input_cut='m1-scoring-ordinal-cohort7-month11-v1'`, `horizon='P1M'`,
`result_kind='QUANTITATIVE'`. M2 V1: `input_cut='m2-savings-ordinal-v1'`,
`horizon='ASSIGN'`, `result_kind='SEGMENT'`.
`generated_at` registrado: `2026-12-07 08:24:38.267000`; `published_at`:
`2026-12-07 08:24:38.466000` (`TIMESTAMP_NTZ`).

### Conteos y segmentos

| Verificación | Esperado | Observado | Estado |
|---|---|---|---|
| Filas M1 | 86 516 | 86 516; 86 516 entidades; 1 `operation_id` | `PASS` |
| Filas M2 V1 | 84 220 | 84 220; 84 220 entidades; 1 `operation_id` | `PASS` |
| Total `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` | 170 736 | 170 736; 2 tareas | `PASS` |
| Nulos M1/M2 (`entity_key`, `input_hash`, `payload_hash`, `operation_id`, identidad ordinal) | 0 | 0 | `PASS` |
| Duplicados por entidad/tarea | 0 | 0 | `PASS` |
| `INDEX_LOW` | ~0.3492 | 29 408 / 84 220 = 0.349181 | `PASS` |
| `INDEX_MID` | ~0.3196 | 26 916 / 84 220 = 0.319592 | `PASS` |
| `INDEX_HIGH` | ~0.3312 | 27 896 / 84 220 = 0.331228 | `PASS` |
| `V_O2_PUBLISHED_CONTROL` | 1 fila X0 | 1 fila; `14724a1a…` | `PASS` |
| `V_O2_PUBLISHED_OPERATIVE` | 0 filas | 0 filas | `PASS` |

QIDs principales: registro M1 `01c8ea18…`; registro M2 `01c8ea18…`; publicación M1
`01c8ea18…`; publicación M2 `01c8ea18…`; verificación de conteos `01c8ea19…`.

### F4, F5 y F9

| Prueba | Esperado | Observado | Estado | QID |
|---|---|---|---|---|
| F4 · reenvío exacto M1 | `IDEMPOTENT_NOOP`; publicación, puntero y `lock_version` sin cambio | `IDEMPOTENT_NOOP`; `75cb6f85…`, lock 1, 86 516 filas | `PASS` | `01c8ea1d…` |
| F4 · reenvío exacto M2 | `IDEMPOTENT_NOOP`; publicación, puntero y `lock_version` sin cambio | `IDEMPOTENT_NOOP`; `0d08fa8b…`, lock 1, 84 220 filas | `PASS` | `01c8ea1d…` |
| F5 · salida incompleta/inexistente | bloqueo sin publicar | `CANDIDATE_NOT_FOUND`; auditoría `PUBLISH_BLOCKED` | `PASS` | `01c8ea1d…` |
| F5 · restauración gobernada no-op | no mover el puntero real | `IDEMPOTENT_NOOP`; auditoría `RESTORE_NOOP` | `PASS` | `01c8ea1d…` |
| F5 · objetivo inválido | `RESTORE_BLOCKED` sin mover el puntero | `RESTORE_BLOCKED`; publicación real intacta | `PASS` | `01c8ea1d…` |
| F5 · dos versiones válidas y restauración | publicar V1/V2 y restaurar V1; auditoría; sin tocar CONTROL/EXPERIMENTAL_ORDINAL | test 08: `MULTI_V1`, `MULTI_V2`, `RESTORE_MULTI`, `FAIL_CLOSED`, `SCOPE_ISOLATION` = `PASS` | `PASS` | `01c8ea1b…`, `01c8ea1c…` |
| F9 · trazabilidad M1 | un `run_id` enlaza candidato, publicado, auditoría y vista | 86 516 en las cuatro etapas; 1 `publication_id`; 1 `operation_id` | `PASS` | `01c8ea1d…` |
| F9 · trazabilidad M2 | un `run_id` enlaza candidato, publicado, auditoría y vista | 84 220 en las cuatro etapas; 1 `publication_id`; 1 `operation_id` | `PASS` | `01c8ea1d…` |

La prueba 08 se ejecutó con datos sintéticos `ME-TEST` en el alcance `CONSUMER`; su
verificación de no interferencia confirmó que el puntero `CONTROL` y los punteros
`EXPERIMENTAL_ORDINAL` de M1/M2 conservaron `operation_id` y `lock_version`.

### Grants

- `GRANT SELECT ON VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL TO ROLE R_AUDITOR`
  re-aplicado/verificado · `01c8ea1e…`.
- `GRANT SELECT ON VIEW EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL TO ROLE R_AUDITOR`
  re-aplicado/verificado · `01c8ea1e…`.
- `SHOW GRANTS` devuelve `SELECT` a `R_AUDITOR` y `OWNERSHIP` de `R_DEV_I2` en ambas vistas.

### Cierre

No se enviaron consultas después de la verificación final `FINAL_SCOPES` /
`FINAL_POINTERS`; `WH_PC4` queda para suspenderse por `auto_suspend=60`. Los IDs
completos y los QID íntegros están en `.private/o2/RESUMEN_QIDS.md`; esta evidencia
pública usa prefijos de ocho caracteres para QID.

## 8. Reconciliación de los `publication_id` históricos de X0

X0 es un control sintético (`TEST-001`, `demo-v1`, `P1M`, `TEST-C1`, resultado `2.5`); no
es una predicción real ni se usa para evaluar modelos. Cada `O2_RESET_CONTROL_X0` reemite
el mismo fixture bajo un `publication_id` nuevo, por lo que un mismo `run_id` puede tener
más de una publicación histórica. Esta sección fija qué UUID corresponde a qué ejecución.

### 8.1 Par solicitado: previo/supersedido inicial v0.1 y vigente

| Rol | `publication_id` | `run_id` | `operation_id` | Origen / contexto de creación | Evidencia exacta |
|---|---|---|---|---|---|
| Previo/supersedido — instalación inicial v0.1 (antes del redespliegue multi-entidad) | `8a5ba7fb-b837-4193-b4eb-a418e70e48ed` | `RUN-X0-M1-T1-20261206` | `op-321d7bd6c9224f8c591a54f25cd97eb0a3011845b89ca9de2e98003132e54f1b` | Suite inicial de 5 pruebas O2 (2026-12-06), Prueba 5; alcance `CONTROL`; estado heredado `PUBLISHED`/`APPROVED`; `supersedes=NULL` | `.private/o2/RESUMEN_QIDS.md` §«Resultados de las 5 pruebas», Prueba 5 (QID `01c8e71a…`) |
| Vigente — tras `O2_RESET_CONTROL_X0` | `14724a1a-51dc-4940-b365-918bae594e77` | `RUN-X0-CONTROL-I3-20261207` | `op-321d7bd6c9224f8c591a54f25cd97eb0a3011845b89ca9de2e98003132e54f1b` | Reset y republicación de la corrida incremental/coexistencia (2026-12-07); alcance `CONTROL`; `PUBLISHED`/`EXPERIMENTAL`; puntero `CONTROL` `GOVERNED_PUBLICATION` v1 | `.private/o2/RESUMEN_QIDS.md` §«O2 incremental» y §«coexistencia» (QIDs `01c8e854…`, `01c8e9d4…`); `docs/evidencias/O2_aceptacion_I2.md` §4 y §7; `docs/evidencias/MANIFIESTO_GOBERNADO_P2.md` |

### 8.2 Identificadores intermedios del mismo `run_id` (conciliación con I3)

| Rol | `publication_id` | `run_id` | `operation_id` | Origen / contexto de creación | Evidencia exacta |
|---|---|---|---|---|---|
| Primera publicación del `run_id` de control | `5f5c1ba3-3ace-4688-ba90-4b839804d4f0` | `RUN-X0-CONTROL-I3-20261207` | `op-321d7bd6c9224f8c591a54f25cd97eb0a3011845b89ca9de2e98003132e54f1b` | Corrida «X0 CONTROL vigente + conciliación F1 C1/C2» (2026-12-07), antes del redeploy multi-entidad | `.private/o2/RESUMEN_QIDS.md` §«X0 CONTROL vigente…» (QIDs `01c8e7f6…`) |
| Publicación consumida por I3 | `1be659d7-1f68-4025-ba8d-1b7d789d10c3` | `RUN-X0-CONTROL-I3-20261207` | `op-321d7bd6c9224f8c591a54f25cd97eb0a3011845b89ca9de2e98003132e54f1b` | Reset de la corrida incremental multi-entidad; es el UUID que I3 registró al consumir `V_O2_PUBLISHED_CONTROL` | `evidence/X0_consumo_i3.md`; `docs/matrices/contribuciones/I3/B5_aceptacion.csv`; `.private/o2/RESUMEN_QIDS.md` §«restauración gobernada, multi-entidad…» (QID `01c8e826…`) |
| Vigente | `14724a1a-51dc-4940-b365-918bae594e77` | `RUN-X0-CONTROL-I3-20261207` | `op-321d7bd6c9224f8c591a54f25cd97eb0a3011845b89ca9de2e98003132e54f1b` | Reset final de la corrida incremental/coexistencia; el puntero `CONTROL` apunta a este UUID | `.private/o2/RESUMEN_QIDS.md` §«O2 incremental» y §«coexistencia»; `docs/evidencias/O2_aceptacion_I2.md` §4 |

### 8.3 Lectura de la reconciliación

- `5f5c1ba3…`, `1be659d7…` y `14724a1a…` comparten `run_id`
  `RUN-X0-CONTROL-I3-20261207` porque son **tres reset/republicaciones del mismo control**,
  no tres ejecuciones predictivas distintas. El `operation_id` se mantiene estable porque
  el payload sintético es idéntico.
- El UUID que consumió I3 (`1be659d7…`) es histórico: quedó supersedido por el reset final
  que dejó vigente `14724a1a…`. `evidence/X0_consumo_i3.md` conserva el ID que I3 vio en su
  verificación; `docs/evidencias/O2_aceptacion_I2.md` y el manifiesto conservan el vigente.
- `8a5ba7fb…` es la instalación inicial v0.1, con otro `run_id`
  (`RUN-X0-M1-T1-20261206`) y el estado heredado `PUBLISHED`/`APPROVED`; también quedó
  supersedida y no corresponde al puntero actual.
- Resultado: **reconciliado**. Hay un único `publication_id` vigente por `run_id`
  (`14724a1a…` para el control actual) y los IDs previos quedan identificados con su
  ejecución y evidencia. Esta sección se elaboró solo con lectura de documentación y del
  registro privado; no se ejecutó DDL/DML ni se movieron punteros.
