# X0 — consumo de control (I3)

Resumen sanitizado de la verificación de consumo de X0 con el rol `R_AUDITOR`.
Los QID, la conexión y cualquier salida adicional quedan en la evidencia privada;
este archivo no contiene credenciales, account locators ni identidades reales.

## Primera verificación

| Campo | Valor observado |
|---|---|
| Vista | `EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL` |
| `run_id` | `RUN-X0-CONTROL-I3-20261207` |
| `publication_id` | `1be659d7…` |
| `operation_id` | `op-321d7bd6…` |
| `publication_scope` | `CONTROL` |
| `model_task` / `model_version` | `M1` / `demo-v1` |
| `entity_key` | `TEST-001` (control sintético, no cliente real) |
| `horizon` / `input_cut` | `P1M` / `TEST-C1` |
| `dataset_version` | `X0-DS-20261206` |
| `result_kind` / `result_num` | `QUANTITATIVE` / `2.5` |
| `status` / `use_status` | `PUBLISHED` / `EXPERIMENTAL` |
| `input_hash` | presente y no nulo |

- Esperado: una única fila de control, `PUBLISHED`/`EXPERIMENTAL`, consistente
  con la interfaz lógica v0.1, sin fuga hacia el puntero operativo.
- Observado: **1 fila** `CONTROL`/`PUBLISHED`/`EXPERIMENTAL`; `run_id`,
  `operation_id`, `publication_id` y `input_hash` coinciden con la corrida
  anunciada por I2. `V_O2_PUBLISHED_OPERATIVE` no es legible con `R_AUDITOR`, lo
  que confirma el aislamiento del consumo operativo.
- Resultado: **PASS** en la verificación de consumo de I3. No se escribió nada;
  la sesión se cerró y `WH_PC4` queda a `auto_suspend`.

## Vigente tras el redespliegue de O2

Verificación I3 del 2026-12-07 a las 16:22:39 UTC, con `R_AUDITOR` y
`WH_PC4`. El esperado era una única fila vigente en CONTROL con las tres
claves comunicadas por I2. Se observó una fila y coincidieron `run_id`,
`operation_id` y `publication_id` (prefijo `14724a1a…`). También se verificaron
`PUBLISHED`, `EXPERIMENTAL`, `M1/demo-v1`, `P1M`, corte `TEST-C1`, resultado
`2.5` y presencia de `input_hash`. **PASS** en el primer intento de
reconciliación del puntero vigente. El registro íntegro se localiza con la
etiqueta `FIN-X0-RECONCILE-I3` en el historial restringido.

La fila de la tabla anterior corresponde a la primera verificación; el
redespliegue de O2 sustituyó su publicación. Las vistas predictivas resuelven
sus ámbitos en `O2_PREDICTIVE_POINTER`. La continuidad usa
`O2_CONTINUITY_POINTER`.
