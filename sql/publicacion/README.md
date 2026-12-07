# publicación

I2 · O2/P1/X0. Publicación idempotente, separación física/lógica candidato vs. publicado,
punteros independientes por alcance y caso de control sintético `X0` (M1) con soporte `M2`.
Todo el DDL se ejecuta exclusivamente en `EXAMEN_G9.DEV_I2`; no modifica PC3/PC4,
`DEV_I1`, `DEV_I3` ni `INTEGRACION`.

## Contrato aplicado

Los nombres físicos siguen `contracts/COMMON.md`. La vista `V_O2_CANDIDATO_CANONICO`
expone el alias en español solicitado para pruebas de X0.

| Semántica solicitada | Columna física | Vista canónica |
|---|---|---|
| tarea | `model_task` | `tarea` |
| modelo_version | `model_version` | `modelo_version` |
| entidad | `entity_key` | `entidad` |
| instante | `prediction_at` | `instante` |
| horizonte | `horizon` | `horizonte` |
| corte | `input_cut` | `corte` |
| result_kind / result_num / result_label / score | igual | igual |
| status / use_status | igual | igual |
| run_id / operation_id / dataset_version / generated_at / input_hash | igual | igual |

`prediction_at` y `generated_at` son `TIMESTAMP_NTZ` en UTC. La serialización de huellas
usa separador `CHR(31)`, `NULL` explícito y orden fijo; excluye `run_id`, `generated_at`
y número de intento.

Contrato `G1` para estados: en publicación, `status='PUBLISHED'` y
`use_status IN ('OPERATIVE','EXPERIMENTAL')`. Una publicación de consumo usa
`OPERATIVE`; una publicación de control/experimental usa `EXPERIMENTAL`.
`use_status` no se confunde con `status`.

## Objetos

| Objeto | Tipo | Uso |
|---|---|---|
| `O2_OPERATION_REGISTRY` | tabla | traza inmutable de operaciones aplicadas (apoyo, no fuente de idempotencia) |
| `O2_SCORING_CANDIDATE` | tabla | candidatos `CANDIDATE` / `EXPERIMENTAL` |
| `O2_SCORING_PUBLISHED` | tabla | historial inmutable `PUBLISHED`; `use_status` `OPERATIVE`/`EXPERIMENTAL`; `publication_scope` = `CONSUMER`, `CONTROL` (X0) o `EXPERIMENTAL_ORDINAL`; `prediction_at` nullable e identidad ordinal (`instant_kind`, `axis_version`, `prediction_cohort`, `prediction_month`) |
| `O2_OPERATION_AUDIT` | tabla | auditoría append-only de intentos: `APPLIED`, `IDEMPOTENT_NOOP`, `COLLISION_BLOCKED`, `PUBLISHED`, `PUBLISH_NOOP`, `PUBLISH_BLOCKED`, `PUBLISH_ROLLED_BACK`, `VALIDATION_BLOCKED`, `RESTORED`, `RESTORE_NOOP`, `RESTORE_BLOCKED`; incluye campos de restauración (alcance, publicación/operación anterior y nueva, marca y motivo) |
| `O2_CONTINUITY_POINTER` | tabla | puntero BI/descriptivo independiente (C2) |
| `O2_PREDICTIVE_POINTER` | tabla | puntero de publicación predictiva; una fila por `pointer_scope` (`CONSUMER`/`CONTROL`) y, en `EXPERIMENTAL_ORDINAL`, una fila por `(pointer_scope, model_task)` para que M1 y M2 coexistan |
| `O2_CANONICAL_PAYLOAD_HASH` | función | SHA-256 del payload canónico v0.1 (con fecha) |
| `O2_DERIVE_OPERATION_ID` | función | operation_id estable v0.1 sin `run_id` ni hora de ejecución |
| `O2_CANONICAL_PAYLOAD_HASH_ORDINAL` | función | SHA-256 del payload canónico ordinal experimental |
| `O2_DERIVE_OPERATION_ID_ORDINAL` | función | operation_id estable de la ruta ordinal (cohorte/mes enteros, sin fecha) |
| `O2_WRITE_AUDIT` | procedimiento | registra un intento en auditoría |
| `O2_WRITE_RESTORE_AUDIT` | procedimiento | registra restauración/bloqueo de puntero con actor/rol, alcance, publication_id/operation_id anterior y nuevo, marca y motivo |
| `O2_REGISTER_CANDIDATE` | procedimiento | inserción idempotente con bloqueo de colisión; admite `DATE_VERIFIED` (v0.1) y `ORDINAL_EXPERIMENTAL` |
| `O2_PUBLISH_CANDIDATE` | procedimiento | promoción atómica de una operación, historial y puntero del alcance |
| `O2_PUBLISH_PUBLICATION` | procedimiento | publicación multi-entidad: publica todos los candidatos de un `run_id` bajo un único `publication_id` y mueve el puntero del alcance |
| `O2_RESTORE_PUBLICATION` | procedimiento | restauración gobernada y auditada del puntero a una publicación existente del mismo alcance; admite publicaciones multi-entidad y es fail-closed ante estados inválidos/no gobernados |
| `O2_RESET_CONTROL_X0` | procedimiento | reset aislado de fixtures X0 y del puntero `CONTROL` (definido en `pruebas/00_reset_control_x0.sql`) |
| `V_O2_PUBLISHED_OPERATIVE` | vista | interfaz de consumo: resuelve por JOIN directo la publicación `PUBLISHED` + `OPERATIVE` + `CONSUMER` apuntada por el puntero (`publication_id`); devuelve todas las entidades de la publicación; fail-closed si el puntero está vacío/`GOVERNED_EMPTY`/ambiguo |
| `V_O2_PUBLISHED_APPROVED` | vista | alias de compatibilidad de `V_O2_PUBLISHED_OPERATIVE` |
| `V_O2_PUBLISHED_CONTROL` | vista | publicación `CONTROL` apuntada por el puntero `CONTROL`; exclusiva de X0 (`DATE_VERIFIED` + `dataset_version LIKE 'X0-%'`); no es interfaz de consumo |
| `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` | vista | última publicación gobernada vigente de M1 y de M2 simultáneamente (JOIN por `model_task` + `publication_id`); exige `use_status='EXPERIMENTAL'`, `instant_kind='ORDINAL_EXPERIMENTAL'` y `axis_version='ordinal-cohort-month/v1'`; entrega `prediction_at` NULL |
| `V_O2_EXPERIMENTAL_PUBLISHED` | vista | alias de `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` (solo puntero ordinal experimental) |
| `V_O2_PUBLICATION_HISTORY` | vista | catálogo histórico sin puntero; acredita la independencia `CONSUMER`/`CONTROL`/`EXPERIMENTAL_ORDINAL` |
| `V_O2_CANDIDATO_CANONICO` | vista | alias en español del esquema canónico para candidatos |
| `V_O2_CONTROL_FIXTURE` | vista | fixtures sintéticos `X0_M1` y `X0_M2`; no evaluación |

## Idempotencia y atomicidad

- La fuente de verdad son las filas de `O2_SCORING_CANDIDATE` y `O2_SCORING_PUBLISHED`.
- Mismo `operation_id` y mismo `payload_hash` → `IDEMPOTENT_NOOP`: no inserta, no muta,
  solo agrega auditoría.
- Mismo `operation_id` y distinto `payload_hash` (por salida o `input_hash`) →
  `COLLISION_BLOCKED`: no inserta y audita el hash entrante y el existente.
- Una nueva huella de entrada para la misma clave lógica requiere una nueva operación;
  nunca se sobrescribe una versión previa. La promoción agrega `supersedes_operation_id`
  apuntando a la publicación inmediatamente anterior de la misma clave y alcance, sin
  actualizar la fila anterior.
- La promoción de `O2_PUBLISH_CANDIDATE` se ejecuta en una transacción explícita
  (`BEGIN TRANSACTION` … `COMMIT`). El bloque `EXCEPTION` hace `ROLLBACK`, audita el
  fallo como `PUBLISH_ROLLED_BACK` y relanza el error. Si falla entre el `INSERT` de la
  publicación y el `UPDATE` del puntero, no queda fila publicada ni puntero a medias, y
  un reintento posterior aplica `PUBLISHED` (no `IDEMPOTENT_NOOP`).
- El parámetro opcional `P_SIMULATE_FAILURE` permite probar esa atomicidad de forma
  controlada. `P_USE_STATUS` es opcional; si se omite, se deriva del alcance
  (`CONSUMER`→`OPERATIVE`, `CONTROL`→`EXPERIMENTAL`).
- Un solo publicador serializado; no se confía en PK/UNIQUE declarativos. El procedimiento
  valida nulabilidad, estados, reglas `QUANTITATIVE`/`CLASS`/`SEGMENT`, finitud y huella.
- `run_id` y `generated_at` identifican la ejecución, no la operación.

## Separación candidato / publicado / control

- Candidato: `status='CANDIDATE'`, `use_status='EXPERIMENTAL'`; no visible a I3.
- Publicado de consumo: `status='PUBLISHED'`, `use_status='OPERATIVE'`,
  `publication_scope='CONSUMER'`; es lo único que expone la vista de consumo.
- Publicado de control: `status='PUBLISHED'`, `use_status='EXPERIMENTAL'`,
  `publication_scope='CONTROL'`; exclusivo de X0 (`DATE_VERIFIED`, `dataset_version LIKE 'X0-%'`).
- Publicado experimental ordinal: `status='PUBLISHED'`, `use_status='EXPERIMENTAL'`,
  `publication_scope='EXPERIMENTAL_ORDINAL'`, `instant_kind='ORDINAL_EXPERIMENTAL'`,
  `prediction_at=NULL`; se expone solo en `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL`.
- Las vistas resuelven por `JOIN` directo contra el `publication_id` del puntero de su
  alcance, no por fecha ni por una sola operación. Por eso una publicación multi-entidad
  conserva **todas** sus entidades visibles. Restaurar el puntero de `V2` a `V1` hace que
  la vista vuelva al conjunto completo de `V1`; las versiones no apuntadas no se exponen.
  Si el puntero está vacío, en `GOVERNED_EMPTY` o es ambiguo, devuelve 0 filas.
- X0 no es una predicción real ni se usa para evaluar modelos.

## Punteros

- `O2_CONTINUITY_POINTER`: `BI_CONTINUITY` → `C2` / `ATT_SUB_CRASH` / `LOCK_VERSION=3`.
- `O2_PREDICTIVE_POINTER`: una fila por `pointer_scope`; `EXPERIMENTAL_ORDINAL` usa una
  fila por `model_task` (`M1` y `M2`), de modo que la publicación de una tarea no desplaza
  a la otra y la restauración se hace por modelo.
  - `CONSUMER`: lo mueve la publicación de consumo y nunca lo reinicia el reset de X0.
  - `CONTROL`: lo mueve la publicación de control X0 y lo reinicia `O2_RESET_CONTROL_X0`.
  - `EXPERIMENTAL_ORDINAL`: lo mueve la publicación ordinal experimental de su `model_task`
    y no lo tocan ni el reset de X0 ni la publicación de consumo.
- `lock_version` es la versión del puntero; el reset de control no modifica la versión
  del puntero `CONSUMER` ni la del `EXPERIMENTAL_ORDINAL`.
- La prueba 5 contrasta el puntero local con `V_PC4_PUBLICATION_STATUS` (solo lectura).

## Restauración gobernada y multi-entidad

- `O2_RESTORE_PUBLICATION(scope, publication_id, operation_id, motivo)` es la única vía
  gobernada para mover el puntero a una publicación anterior. No muta las filas publicadas.
- Valida alcance, motivo, existencia de la publicación objetivo en el mismo alcance y un
  único puntero en estado `GOVERNED_EMPTY`/`GOVERNED_PUBLICATION`. Cuenta
  `publication_id` distintos, por lo que admite publicaciones multi-entidad. Cualquier
  estado inválido, ambiguo o no gobernado devuelve `RESTORE_BLOCKED` sin mover el puntero
  (fail-closed).
- Cada restauración escribe auditoría append-only con actor/rol (`CURRENT_USER`/
  `CURRENT_ROLE`), `pointer_scope`, `publication_id` y `operation_id` anterior/nuevo,
  `is_restoration=TRUE`, `restore_motive` y `outcome` `RESTORED`/`RESTORE_NOOP`/
  `RESTORE_BLOCKED`. La publicación también audita el cambio de puntero con los mismos
  campos (`outcome='PUBLISHED'`, `is_restoration=FALSE`).
- `O2_PUBLISH_PUBLICATION(run_id, scope, ...)` publica todos los candidatos de un mismo
  `run_id` bajo un único `publication_id`; el puntero del alcance mueve a ese lote y la
  vista devuelve todas sus entidades simultáneamente.
- La prueba 8 verifica que una publicación multi-entidad de `CONSUMER` devuelve todas sus
  entidades (3 en V1, 2 en V2), que la restauración a V1 recupera el conjunto completo de
  3 entidades con auditoría, y que objetivos cruzados, motivos vacíos, objetivos
  inexistentes y estados no gobernados se rechazan sin mover el puntero. También comprueba
  que `CONTROL` y `EXPERIMENTAL_ORDINAL` conservan puntero y `lock_version`.

## M1/M2 experimental

- `O2_PUBLISH_CANDIDATE` acepta `model_task` `M1` y `M2`. El canal de consumo exige
  `publication_scope='CONSUMER'` + `use_status='OPERATIVE'`; una salida `EXPERIMENTAL`
  en `CONSUMER` se bloquea (`VALIDATION_BLOCKED`).
- La ruta experimental vive en `publication_scope='EXPERIMENTAL_ORDINAL'` y en el puntero
  `EXPERIMENTAL_ORDINAL`; no se mezcla con `CONTROL` (X0) ni con `CONSUMER`.
- Identidad ordinal (contrato 91ce30e): `instant_kind='ORDINAL_EXPERIMENTAL'`,
  `prediction_at=NULL`, `axis_version`, `prediction_cohort`, `prediction_month`.
  M1 usa `horizon='P1M'`; M2 usa `horizon='ASSIGN'`, `result_kind='SEGMENT'`,
  `result_num=NULL` y `result_label` obligatorio.
- `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` (alias `V_O2_EXPERIMENTAL_PUBLISHED`) resuelve
  el puntero ordinal por `(model_task, publication_id)`: devuelve simultáneamente la última
  publicación gobernada de M1 y la de M2, con todas sus entidades y
  `axis_version='ordinal-cohort-month/v1'`. Publicar o restaurar M1 no desplaza a M2 ni
  viceversa. `V_O2_PUBLICATION_HISTORY` conserva el historial y acredita la independencia
  de alcances.
- `V_O2_PUBLISHED_OPERATIVE` no se contamina con salidas experimentales ni con X0.
  La prueba 9 publica M1 y M2 (M2 con dos entidades) y comprueba que ambos coexisten en la
  vista con `axis_version='ordinal-cohort-month/v1'`; luego publica una nueva versión de M1
  sin desplazar M2, restaura el puntero de M1 por modelo, rechaza M2 en
  `CONTROL`/`CONSUMER` y confirma que `CONTROL` y `CONSUMER` siguen intactos.

## Orden de ejecución

```text
sql/publicacion/01_objetos_base.sql
sql/publicacion/02_funciones_idempotencia.sql
sql/publicacion/03_procedimiento_registro_candidato.sql
sql/publicacion/04_procedimiento_publicacion.sql
sql/publicacion/05_vistas_consumo.sql
sql/publicacion/06_fixtures_y_punteros.sql
```

Pruebas controladas (X0):

```text
sql/publicacion/pruebas/00_reset_control_x0.sql   -- solo fixtures X0/X0_M2 y puntero CONTROL
sql/publicacion/pruebas/01_prueba_insercion_x0.sql
sql/publicacion/pruebas/02_prueba_idempotencia.sql
sql/publicacion/pruebas/03_prueba_colision.sql
sql/publicacion/pruebas/04_prueba_aislamiento.sql
sql/publicacion/pruebas/05_prueba_punteros.sql
sql/publicacion/pruebas/06_soporte_m2.sql          -- complementario
sql/publicacion/pruebas/07_prueba_atomicidad_y_regresion_i3.sql
sql/publicacion/pruebas/08_prueba_multientidad_restauracion.sql
sql/publicacion/pruebas/09_prueba_integracion_m1_m2_experimental.sql
```

El reset solo elimina filas sintéticas `X0`/`X0_M2` de este esquema y solo reinicia el
puntero `CONTROL`. La auditoría de producción es append-only; no se ejecuta limpieza de
PC4 ni de objetos heredados. Las pruebas 7, 8 y 9 limpian únicamente sus propias
operaciones sintéticas de consumo/experimentales.

## Resultado de la corrida de control (resumen sanitizado)

| Prueba | Esperado | Observado |
|---|---|---|
| 1. Inserción X0 | `APPLIED`, 1 candidato | 1 candidato `CANDIDATE/EXPERIMENTAL`, `result_num=2.5`, `result_label=NULL`, `score=NULL` |
| 2. Idempotencia exacta | `IDEMPOTENT_NOOP`, sin duplicar | 1→1 candidato, 1→1 registro, 0→0 publicado, `run_id` original preservado |
| 3. Colisión (salida y huella) | `COLLISION_BLOCKED` y auditoría | 2 bloqueos, 0 filas nuevas, hashes entrante/existente auditados |
| 4. Aislamiento | 0 filas de X0 en vista de consumo | 0 operativas, 0 por entidad, candidato presente (1) |
| 5. Punteros | BI=C2; `CONTROL` gobernado; `CONSUMER` intacto | `C2`→`C2`; `CONTROL` `GOVERNED_EMPTY`→`GOVERNED_PUBLICATION`, `use_status=EXPERIMENTAL`; `CONSUMER` sin cambios |
| 7A. Atomicidad | rollback total y reintento `PUBLISHED` | sin fila publicada, puntero intacto, auditoría `PUBLISH_ROLLED_BACK`, reintento aplicado |
| 7B. Dos versiones | 1 fila vigente `PUBLISHED/OPERATIVE` | 2 versiones históricas, vista expone 1 fila (la vigente) |
| 7C. Reset X0 | puntero `CONSUMER` y versión intactos | `operation_id`, `publication_id` y `lock_version` sin cambios |
| 7D. Restauración `V1 -> V2 -> V1` | vista devuelve la publicación apuntada, no la más reciente | `V1` visible; tras `V2`, `V2` visible; al restaurar puntero a `V1` con `O2_RESTORE_PUBLICATION`, solo `V1`, 0 filas de `V2` y auditoría `RESTORED` con publicación previa/nueva |
| 8. Multi-entidad + restauración | todas las entidades de la publicación vigente visibles; restauración completa y auditable; fail-closed | V1 multi-entidad devuelve 3/3 entidades bajo 1 `publication_id`; V2 devuelve 2 y oculta V1; restaurar a V1 recupera las 3 entidades (0 de V2) con auditoría `RESTORED` (V2→V1); 4 `RESTORE_BLOCKED` sin mover puntero; `CONTROL`/`EXPERIMENTAL_ORDINAL` intactos |
| 9. M2 ordinal y separación de alcances | M2 `SEGMENT`/`ASSIGN`/ordinal/`prediction_at NULL`; `CONTROL`=X0; `EXPERIMENTAL_ORDINAL` solo ordinal; `CONSUMER` operativo | M2 multi-entidad (2 entidades) visible con `instant_kind=ORDINAL_EXPERIMENTAL`, `prediction_at=NULL`, `horizon=ASSIGN`, `result_kind=SEGMENT`, `result_num=NULL`; alias experimental devuelve 2; `CONTROL`, `CONSUMER` y X0 fuera; M2 en `CONTROL`/`CONSUMER` bloqueado; restauración ordinal M2→M1 OK; `V_O2_PUBLISHED_OPERATIVE`=0 |

Evidencia íntegra, QIDs y salidas completas se conservan en almacenamiento privado de I2;
este repositorio público no incluye QIDs, credenciales ni datos reales. La corrida
incremental del 2026-12-07 se ejecutó con la identidad de desarrollo de I2 (`R_DEV_I2`)
sobre `WH_PC4` y esquema `EXAMEN_G9.DEV_I2`. Terminó con `X0` vigente solo en `CONTROL`
(`RUN-X0-CONTROL-I3-20261207`, `publication_id=14724a1a…`),
puntero `CONSUMER` en `GOVERNED_EMPTY`, puntero `EXPERIMENTAL_ORDINAL` en `GOVERNED_EMPTY`
y `V_O2_PUBLISHED_OPERATIVE` en 0 filas. No se enviaron consultas después de la
verificación final para permitir que `WH_PC4` se suspenda por `auto_suspend=60`;
`R_DEV_I2` no tiene `OPERATE` sobre el warehouse.
