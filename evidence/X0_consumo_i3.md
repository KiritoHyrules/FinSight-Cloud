# X0 — consumo de control (I3)

Resumen sanitizado de la verificación de consumo de X0 con el rol `R_AUDITOR`.
Los QID, la conexión y cualquier salida adicional quedan en la evidencia privada;
este archivo no contiene credenciales, account locators ni identidades reales.

| Campo | Valor observado |
|---|---|
| Vista | `EXAMEN_G9.DEV_I2.V_O2_PUBLISHED_CONTROL` |
| `run_id` | `RUN-X0-CONTROL-I3-20261207` |
| `publication_id` | `1be659d7-1f68-4025-ba8d-1b7d789d10c3` |
| `operation_id` | `op-321d7bd6c9224f8c591a54f25cd97eb0a3011845b89ca9de2e98003132e54f1b` |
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
