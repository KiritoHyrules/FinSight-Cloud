# Manifiesto gobernado P2 · publicación real M1 + M2 V1

Documento de handoff para `I3` (consumo/F5 visible) e `I1` (consolidación de B4/B7 y
capítulo 4). Usa identidades funcionales; no contiene nombres personales, credenciales,
account locators ni datos crudos. Los IDs completos y QID íntegros están en el registro
privado `.private/o2/RESUMEN_QIDS.md`; este manifiesto público usa prefijos de ocho
caracteres.

```text
ID / propietario / rama / PR / SHA:
  P2 / I2 / feat/i2-real-pipeline-and-monitoring / PR pendiente / base d68833b
Estado de trabajo / resultado de aceptación:
  Review / PASS para publicación real M1+M2, F4, F5 y F9.
  F5 visible en tablero y A3 quedan a cargo de I3; no se declaran cerrados aquí.
Cambios y contrato usado:
  contracts/COMMON.md v0.1 y contracts/ORDINAL_EXTENSION.md (ruta ordinal ratificada).
  Uso de O2_REGISTER_CANDIDATE, O2_PUBLISH_PUBLICATION, O2_RESTORE_PUBLICATION y
  V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL. Nuevo script reproducible:
  sql/publicacion/10_publicacion_real_experimental_m1_m2.sql
Comandos o consultas reproducibles:
  1) Verificar SELECT en V_M1_SCORING_INPUT, V_M1_FROZEN_COEFFICIENTS,
     V_M2_SAVINGS_INPUT_V1 y V_M2_SAVINGS_METADATA_V1 (sin V2 ni period_9).
  2) Ejecutar sql/publicacion/10_publicacion_real_experimental_m1_m2.sql con la
     conexión individual de I2 (R_DEV_I2 / WH_PC4 / EXAMEN_G9.DEV_I2).
  3) Ejecutar las verificaciones F4/F5/F9 sobre la publicación resultante.
  No se usa Start-Sleep. No se envían consultas después de la verificación final.
Recurso cloud / rol / run_id o QID / fecha / corte / versiones:
  Snowflake · WH_PC4 X-Small auto_suspend=60 · R_DEV_I2 · EXAMEN_G9.DEV_I2.
  Fecha: 2026-12-07. axis_version=ordinal-cohort-month/v1; cohorte 7; mes 11.
  M1: run_id RUN-M1-REAL-EXPORD-20261207; publication_id 75cb6f85…;
      operation_id op-e78d9538…; input_hash 1400263c…;
      config_hash 3d53685af1f9644e34b39f649d0f89dd93e7dcb8e6e04d82f3cc9a22fe726433;
      model_version m1-ols-m1-liab-v1-3d53685af1f9-m1-fit-2;
      input_cut m1-scoring-ordinal-cohort7-month11-v1; horizon P1M;
      result_kind QUANTITATIVE; 86 516 filas / 86 516 entidades.
  M2 V1: run_id RUN-M2-REAL-EXPORD-20261207; publication_id 0d08fa8b…;
      operation_id op-7eb191bb…; input_hash f46028c4…;
      config_hash bbd2d79298cd1b7a3a6e39523ac80d95c11f87be241c762e8b5938dab3fc198a;
      model_version m2-savings-segmentation-v1;
      input_cut m2-savings-ordinal-v1; horizon ASSIGN;
      result_kind SEGMENT; 84 220 filas / 84 220 entidades.
  Total V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL: 170 736 filas.
  Segmentos M2: INDEX_LOW 0.349181; INDEX_MID 0.319592; INDEX_HIGH 0.331228.
  V_O2_PUBLISHED_CONTROL: 1 fila X0 (14724a1a…).
  V_O2_PUBLISHED_OPERATIVE: 0 filas.
Entrada / esperado / observado / primer fallo y reintentos:
  Entrada M1: cohorte 7, mes 11, dataset m1-liab-v1, coeficientes congelados.
  Entrada M2 V1: cohorte 7, ventana consecutiva 9-11, ancla 11, escala y cortes
  congelados del artefacto V1.
  Esperado: 86 516 + 84 220 = 170 736 filas, sin duplicados ni nulos indebidos.
  Observado: 86 516 + 84 220 = 170 736; 0 duplicados; 0 nulos en los campos
  obligatorios; F4/F5/F9 PASS.
  Primer fallo registrado: el intento de acceso previo del 2026-12-07 devolvió
  “Schema EXAMEN_G9.DEV_I1 does not exist or not authorized” antes de los grants.
  Reintento: tras el otorgamiento de SELECT, la verificación de acceso pasó y la
  corrida real se ejecutó sin reintentos.
Evidencia autorizada (índice sanitizado en repo):
  docs/evidencias/O2_aceptacion_I2.md (§7)
  docs/evidencias/A1_A2_monitoreo_I2.md
  docs/matrices/contribuciones/I2/B4_publicacion.csv
  docs/matrices/contribuciones/I2/B5_aceptacion.csv
  sql/publicacion/10_publicacion_real_experimental_m1_m2.sql
  Registro privado autorizado: .private/o2/RESUMEN_QIDS.md
Consumo observado / presupuesto restante verificado por I2 si aplica:
  No se midió consumo adicional específico en esta corrida. Sin facturación, sin
  servicios nuevos; WH_PC4 X-Small con auto_suspend=60. I2 mantiene la verificación
  de saldo gratuito/vigencia de G0.
Limitaciones y siguiente dependencia:
  M1 sigue EXPERIMENTAL (no operativo; perdió contra persistencia). M2 V1 sigue
  EXPERIMENTAL. No se consultó V2 ni period_9. No se modificó DEV_I3 ni el tablero.
  Siguiente: I3 consume V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL, verifica F5 visible y
  ejecuta A3; I1 consolida B4/B7 y el capítulo 4. La restauración de dos versiones
  se verificó con el test 08 sobre CONSUMER sintético, sin interferir con M1/M2.
Revisor / fecha:
  I3 (consumo/F5 visible) e I1 (consolidación) / pendiente · 2026-12-07
```

## Trazabilidad F4/F5/F9

| Prueba | Observado | Estado |
|---|---|---|
| F4 M1 | reenvío `IDEMPOTENT_NOOP`; `75cb6f85…`, lock 1, 86 516 filas sin cambio | `PASS` |
| F4 M2 | reenvío `IDEMPOTENT_NOOP`; `0d08fa8b…`, lock 1, 84 220 filas sin cambio | `PASS` |
| F5 real | operación inexistente → `CANDIDATE_NOT_FOUND`; restore no-op → `IDEMPOTENT_NOOP`; objetivo inválido → `RESTORE_BLOCKED`; publicación real intacta | `PASS` |
| F5 dos versiones (test 08) | `MULTI_V1`, `MULTI_V2`, `RESTORE_MULTI`, `FAIL_CLOSED`, `SCOPE_ISOLATION` = `PASS`; CONTROL y EXPERIMENTAL_ORDINAL sin cambio | `PASS` |
| F9 M1 | 86 516 en candidato, publicado, auditoría y vista; 1 `publication_id`; 1 `operation_id` | `PASS` |
| F9 M2 | 84 220 en candidato, publicado, auditoría y vista; 1 `publication_id`; 1 `operation_id` | `PASS` |

## Grants

- `SELECT` sobre `V_O2_PUBLISHED_CONTROL` para `R_AUDITOR`: verificado.
- `SELECT` sobre `V_O2_PUBLISHED_EXPERIMENTAL_ORDINAL` para `R_AUDITOR`: verificado.
- `OWNERSHIP` de ambas vistas en `R_DEV_I2`. No se abrió acceso a candidatos,
  tablas internas, artefactos ni etiquetas.

## Cierre operativo

No se enviaron consultas después de la verificación final `FINAL_SCOPES` /
`FINAL_POINTERS`; se deja que `WH_PC4` se suspenda por `auto_suspend=60`. No se usó
`Start-Sleep` en ninguna etapa.
