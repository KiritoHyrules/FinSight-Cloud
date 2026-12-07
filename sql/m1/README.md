# sql/m1

DDL y procedimientos de M1. **Ejecutado el 2026‑12‑07** en `EXAMEN_G9.DEV_I1` bajo la
autorización `GH-ISSUE-4 / AUTH-I2-DEV_I1-20261206`: carga verificada, puerta de calidad en
verde y ajuste `ORDINAL_B`. El resultado fue `EXPERIMENTAL_BASELINE_PREFERRED`, así que
`M1_FREEZE` y `M1_HOLDOUT_EVALS` siguen vacías: la prueba reservada nunca se abrió.

## Orden estricto

Cada archivo supone que el anterior terminó bien, y el orquestador lo impone.

| Archivo | Qué hace | Idempotente |
|---|---|---|
| `00_bootstrap.sql` | File format, stage, staging, manifiesto, fases, tablas derivadas, tablas de evidencia | Sí, `IF NOT EXISTS`, sin `CREATE OR REPLACE` sobre evidencia |
| `01_manifest.sql` | Registra conteos y hashes medidos, y las grillas de fase A y B | Sí, `MERGE` |
| `10_ingest.sql` | `COPY INTO` y verificación de carga (filas, grano, entidades, nulos, meses, períodos) | Acumulativo; `ON_ERROR = ABORT_STATEMENT` |
| `20_dataset.sql` | `M1_BUILD_DATASET` (TRUNCATE + INSERT), vistas `M1_EVALUATION`, `M1_FIT_INPUT`, `M1_QUALITY` | Sí; **se niega** si ya existe un freeze |
| `30_gate.sql` | `M1_QUALITY_GATE`: lanza error ante cualquier incumplimiento | Sí |
| `40_fit.sql` | `M1_FIT`: TRAIN + VALIDATION, vía `M1_FIT_INPUT`, que no ve TEST | Sí (agrega filas) |
| `41_freeze.sql` | `M1_FREEZE_CONFIG`: una fila por dataset, ligada a artefacto, dataset y código | Sí (falla si ya hay freeze) |
| `50_holdout.sql` | `M1_EVALUATE_HOLDOUT`: puntúa el artefacto congelado, sin reajustar | Una selección; auditorías aparte |

Driver: `scripts/m1_remote.py --stage {bootstrap,register,upload,ingest,build,gate,fit,freeze,holdout,all}`.
`all` llega hasta el freeze y **nunca** incluye el holdout.

## Garantías del diseño

- **Orden real.** No se construyen features antes de verificar la carga: `M1_BUILD_DATASET`
  se niega con staging vacío y el orquestador se detiene si las filas cargadas no coinciden
  con el manifiesto.
- **Sin fuga de TEST en el ajuste.** `M1_FIT` lee `M1_FIT_INPUT`, una vista que excluye TEST.
  Ya no existe el patrón de calcular métricas con `PHASE IN ('VALIDATION','TEST')` y
  descartarlas después: las etiquetas de prueba no se leen.
- **Puerta ejecutable.** `M1_QUALITY_GATE` distingue candidatos de pares elegibles: una
  etiqueta ausente es una exclusión cuantificada; un duplicado, un nulo de feature o un
  conteo que no reconcilia con el manifiesto son fallos y detienen el flujo.
- **Evidencia preservada.** `M1_FREEZE`, `M1_RUNS`, `M1_METRICS`, `M1_ARTIFACTS` y
  `M1_HOLDOUT_EVALS` se crean con `IF NOT EXISTS` y solo reciben `INSERT`. Una segunda
  corrida agrega filas; no reemplaza la configuración congelada.
- **Una sola selección.** La clave primaria de `M1_HOLDOUT_EVALS` `(config_hash, purpose,
  audit_id)` impide una segunda pasada de selección. Las auditorías exigen identificador y
  reutilizan el artefacto sin modificarlo.
- **Sin fechas inventadas.** `M1_PHASES` guarda cohortes y meses, no calendario.

## Secuencia (cuando esté autorizado)

```
python scripts/m1_remote.py --stage all \
    --dataset-version m1-liab-v1 --file <ruta>/m1_liabilities_savings.csv.gz \
    --sha256 81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1 \
    --authorization "<referencia I2>" --protocol-variant ORDINAL_B --freeze-by ADOLFO_CANALES

python scripts/m1_remote.py --stage holdout ... --holdout-freeze <config_hash>
```

El `config_hash` lo imprime el stage `fit`. Se congela con una decisión humana y solo
entonces se llama al holdout. Congelar después de mirar TEST anularía la prueba.
