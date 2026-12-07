# O2 · aceptación de publicación (I2)

Evidencia sanitizada de la tarjeta O2/P1/X0. Identidades funcionales `I1`, `I2` e `I3`;
entorno `EXAMEN_G9.DEV_I2` sobre `WH_PC4` (X-Small, `auto_suspend=60 s`). Sin datos reales,
sin credenciales y sin account locators. Los QID completos y los `publication_id` se
conservan en el registro privado `.private/o2/RESUMEN_QIDS.md`; aquí se citan con prefijo
de ocho caracteres.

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
```

Los QID completos, `publication_id` y salidas íntegras quedan en el registro privado
autorizado (`.private/o2/RESUMEN_QIDS.md`). No se enviaron consultas después de la
verificación final para permitir la suspensión de `WH_PC4`.
