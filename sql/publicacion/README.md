# publicación

I2 · O2/P1/X0. Publicación idempotente, separación física/lógica candidato vs. publicado,
punteros independientes y caso de control sintético `X0` (M1) con soporte `M2`.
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

## Objetos

| Objeto | Tipo | Uso |
|---|---|---|
| `O2_OPERATION_REGISTRY` | tabla | traza inmutable de operaciones aplicadas (apoyo, no fuente de idempotencia) |
| `O2_SCORING_CANDIDATE` | tabla | candidatos `CANDIDATE` / `EXPERIMENTAL` |
| `O2_SCORING_PUBLISHED` | tabla | historial inmutable `PUBLISHED` / `APPROVED`; `publication_scope` = `CONSUMER` o `CONTROL` |
| `O2_OPERATION_AUDIT` | tabla | auditoría append-only de intentos: `APPLIED`, `IDEMPOTENT_NOOP`, `COLLISION_BLOCKED`, `PUBLISHED`, `PUBLISH_NOOP`, `PUBLISH_BLOCKED`, `VALIDATION_BLOCKED` |
| `O2_CONTINUITY_POINTER` | tabla | puntero BI/descriptivo independiente (C2) |
| `O2_PREDICTIVE_POINTER` | tabla | puntero de publicación predictiva independiente |
| `O2_CANONICAL_PAYLOAD_HASH` | función | SHA-256 del payload canónico |
| `O2_DERIVE_OPERATION_ID` | función | operation_id estable sin `run_id` ni hora de ejecución |
| `O2_WRITE_AUDIT` | procedimiento | registra un intento en auditoría |
| `O2_REGISTER_CANDIDATE` | procedimiento | inserción idempotente con bloqueo de colisión |
| `O2_PUBLISH_CANDIDATE` | procedimiento | promoción explícita, historial y puntero predictivo |
| `V_O2_PUBLISHED_APPROVED` | vista | única interfaz de consumo de I3: `PUBLISHED` + `APPROVED` + `CONSUMER` |
| `V_O2_PUBLISHED_CONTROL` | vista | auditoría de publicaciones `CONTROL`; no es interfaz de consumo |
| `V_O2_CANDIDATO_CANONICO` | vista | alias en español del esquema canónico para candidatos |
| `V_O2_CONTROL_FIXTURE` | vista | fixtures sintéticos `X0_M1` y `X0_M2`; no evaluación |

## Idempotencia

- La fuente de verdad son las filas de `O2_SCORING_CANDIDATE` y `O2_SCORING_PUBLISHED`.
- Mismo `operation_id` y mismo `payload_hash` → `IDEMPOTENT_NOOP`: no inserta, no muta,
  solo agrega auditoría.
- Mismo `operation_id` y distinto `payload_hash` (por salida o `input_hash`) →
  `COLLISION_BLOCKED`: no inserta y audita el hash entrante y el existente.
- Una nueva huella de entrada para la misma clave lógica requiere una nueva operación;
  nunca se sobrescribe una versión previa. La promoción agrega `supersedes_operation_id`
  apuntando a la publicación inmediatamente anterior de la misma clave y alcance, sin
  actualizar la fila anterior.
- Un solo publicador serializado; no se confía en PK/UNIQUE declarativos. El procedimiento
  valida nulabilidad, estados, reglas `QUANTITATIVE`/`CLASS`/`SEGMENT`, finitud y huella.
- `run_id` y `generated_at` identifican la ejecución, no la operación.

## Separación candidato / publicado / control

- Candidato: `status='CANDIDATE'`, `use_status='EXPERIMENTAL'`; no visible a I3.
- Publicado de consumo: `status='PUBLISHED'`, `use_status='APPROVED'`,
  `publication_scope='CONSUMER'`; es lo único que expone `V_O2_PUBLISHED_APPROVED`.
- Publicado de control: `status='PUBLISHED'`, `use_status='APPROVED'`,
  `publication_scope='CONTROL'`; valida el cableado de X0 y queda fuera del consumo.
- X0 no es una predicción real ni se usa para evaluar modelos.

## Punteros

- `O2_CONTINUITY_POINTER`: `BI_CONTINUITY` → `C2` / `ATT_SUB_CRASH` / `LOCK_VERSION=3`.
- `O2_PREDICTIVE_POINTER`: arranca en `GOVERNED_EMPTY` y la publicación lo mueve a
  `GOVERNED_PUBLICATION`. No comparte tabla ni columnas con el puntero BI.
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
sql/publicacion/pruebas/00_reset_control_x0.sql   -- solo fixtures X0/X0_M2
sql/publicacion/pruebas/01_prueba_insercion_x0.sql
sql/publicacion/pruebas/02_prueba_idempotencia.sql
sql/publicacion/pruebas/03_prueba_colision.sql
sql/publicacion/pruebas/04_prueba_aislamiento.sql
sql/publicacion/pruebas/05_prueba_punteros.sql
sql/publicacion/pruebas/06_soporte_m2.sql          -- complementario
```

El reset solo elimina filas sintéticas `X0`/`X0_M2` de este esquema. La auditoría de
producción es append-only; no se ejecuta limpieza de PC4 ni de objetos heredados.

## Resultado de la corrida de control (resumen sanitizado)

| Prueba | Esperado | Observado |
|---|---|---|
| 1. Inserción X0 | `APPLIED`, 1 candidato | 1 candidato `CANDIDATE/EXPERIMENTAL`, `result_num=2.5`, `result_label=NULL`, `score=NULL` |
| 2. Idempotencia exacta | `IDEMPOTENT_NOOP`, sin duplicar | 1→1 candidato, 1→1 registro, 0→0 publicado, `run_id` original preservado |
| 3. Colisión (salida y huella) | `COLLISION_BLOCKED` y auditoría | 2 bloqueos, 0 filas nuevas, hashes entrante/existente auditados |
| 4. Aislamiento | 0 filas de X0 en vista aprobada | 0 aprobadas, 0 por entidad, candidato presente (1) |
| 5. Punteros | BI=C2; predictivo gobernado y separado | `C2`→`C2`; `GOVERNED_EMPTY`→`GOVERNED_PUBLICATION`, scope `CONTROL`, X0 consumidor=0 |

Verificación adicional de evolución de versión (transacción revertida): una segunda
publicación de la misma clave lógica, con `input_cut` y huella distintos, se publica con
`supersedes_operation_id` igual a la operación original; la fila original conserva
`supersedes_operation_id=NULL` y su valor `2.5`. El `ROLLBACK` deja solo la publicación
original y el puntero predictivo en `GOVERNED_PUBLICATION`.

Evidencia íntegra, QIDs y salidas completas se conservan en almacenamiento privado de I2;
este repositorio público no incluye QIDs, credenciales ni datos reales. La corrida se
ejecutó con la identidad de desarrollo de I2 (`R_DEV_I2`) sobre `WH_PC4` y finalizó con
`WH_PC4` en `SUSPENDED`. `R_DEV_I2` no tiene `OPERATE` sobre el warehouse; la suspensión
se verificó por `auto_suspend=60` tras la última consulta.
