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
| `O2_SCORING_PUBLISHED` | tabla | historial inmutable `PUBLISHED`; `use_status` `OPERATIVE`/`EXPERIMENTAL`; `publication_scope` = `CONSUMER` o `CONTROL` |
| `O2_OPERATION_AUDIT` | tabla | auditoría append-only de intentos: `APPLIED`, `IDEMPOTENT_NOOP`, `COLLISION_BLOCKED`, `PUBLISHED`, `PUBLISH_NOOP`, `PUBLISH_BLOCKED`, `PUBLISH_ROLLED_BACK`, `VALIDATION_BLOCKED` |
| `O2_CONTINUITY_POINTER` | tabla | puntero BI/descriptivo independiente (C2) |
| `O2_PREDICTIVE_POINTER` | tabla | puntero de publicación predictiva; una fila por `pointer_scope` (`CONSUMER`/`CONTROL`) |
| `O2_CANONICAL_PAYLOAD_HASH` | función | SHA-256 del payload canónico |
| `O2_DERIVE_OPERATION_ID` | función | operation_id estable sin `run_id` ni hora de ejecución |
| `O2_WRITE_AUDIT` | procedimiento | registra un intento en auditoría |
| `O2_REGISTER_CANDIDATE` | procedimiento | inserción idempotente con bloqueo de colisión |
| `O2_PUBLISH_CANDIDATE` | procedimiento | promoción atómica, historial y puntero predictivo por alcance |
| `O2_RESET_CONTROL_X0` | procedimiento | reset aislado de fixtures X0 y del puntero `CONTROL` (definido en `pruebas/00_reset_control_x0.sql`) |
| `V_O2_PUBLISHED_OPERATIVE` | vista | interfaz de consumo: resuelve por JOIN directo la publicación `PUBLISHED` + `OPERATIVE` + `CONSUMER` apuntada por el puntero (`publication_id` + `operation_id`); fail-closed si el puntero está vacío/`GOVERNED_EMPTY`/ambiguo |
| `V_O2_PUBLISHED_APPROVED` | vista | alias de compatibilidad de `V_O2_PUBLISHED_OPERATIVE` |
| `V_O2_PUBLISHED_CONTROL` | vista | publicación `CONTROL` apuntada por el puntero `CONTROL` (JOIN directo, no fecha); no es interfaz de consumo |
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
  `publication_scope='CONTROL'`; valida el cableado de X0 y queda fuera del consumo.
- La vista de consumo resuelve por `JOIN` directo la publicación exacta referenciada por
  el puntero `CONSUMER` (`publication_id` + `operation_id`), no por fecha. Restaurar el
  puntero de `V2` a `V1` hace que la vista vuelva a `V1`; las versiones no apuntadas no
  se exponen. Si el puntero está vacío, en `GOVERNED_EMPTY` o es ambiguo, devuelve 0 filas.
- X0 no es una predicción real ni se usa para evaluar modelos.

## Punteros

- `O2_CONTINUITY_POINTER`: `BI_CONTINUITY` → `C2` / `ATT_SUB_CRASH` / `LOCK_VERSION=3`.
- `O2_PREDICTIVE_POINTER`: una fila por `pointer_scope`.
  - `CONSUMER`: lo mueve la publicación de consumo y nunca lo reinicia el reset de X0.
  - `CONTROL`: lo mueve la publicación de control y lo reinicia `O2_RESET_CONTROL_X0`.
- `lock_version` es la versión del puntero; el reset de control no modifica la versión
  del puntero `CONSUMER`.
- La prueba 5 contrasta el puntero local con `V_PC4_PUBLICATION_STATUS` (solo lectura).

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
```

El reset solo elimina filas sintéticas `X0`/`X0_M2` de este esquema y solo reinicia el
puntero `CONTROL`. La auditoría de producción es append-only; no se ejecuta limpieza de
PC4 ni de objetos heredados. La prueba 7 limpia únicamente sus propias operaciones
sintéticas de consumo.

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
| 7D. Restauración `V1 -> V2 -> V1` | vista devuelve la publicación apuntada, no la más reciente | `V1` visible; tras `V2`, `V2` visible; al restaurar puntero a `V1`, solo `V1` y 0 filas de `V2` |

Evidencia íntegra, QIDs y salidas completas se conservan en almacenamiento privado de I2;
este repositorio público no incluye QIDs, credenciales ni datos reales. La corrida se
ejecutó con la identidad de desarrollo de I2 (`R_DEV_I2`) sobre `WH_PC4` y finalizó con
`WH_PC4` en `SUSPENDED`. `R_DEV_I2` no tiene `OPERATE` sobre el warehouse; la suspensión
se verificó por `auto_suspend=60` tras la última consulta.
