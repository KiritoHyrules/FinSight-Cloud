# sql/m1

DDL y procedimientos de M1. **Ejecutado el 2026‑12‑07** en `EXAMEN_G9.DEV_I1` bajo la
autorización `GH-ISSUE-4 / AUTH-I2-DEV_I1-20261206`: carga verificada, puerta de calidad en
verde y ajuste `ORDINAL_B`. El resultado fue `EXPERIMENTAL_BASELINE_PREFERRED`. El cierre posterior congeló el artefacto y abrió la prueba reservada una sola vez; `M1_FREEZE` tiene una fila y `M1_HOLDOUT_EVALS` una sola reserva.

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
| `41_freeze.sql` | `M1_FREEZE_CONFIG`: el ejecutor elige un run con evidencia; guarda la grilla, configuración, criterio y coeficientes | Rechaza un segundo freeze |
| `50_holdout.sql` | `M1_EVALUATE_HOLDOUT`: puntúa el artefacto congelado, sin reajustar | Una selección; auditorías aparte |

Driver: `scripts/m1_remote.py --stage {bootstrap,register,upload,ingest,build,gate,fit,freeze,holdout,all}`.
`all` termina después de VALIDATION y **nunca** incluye freeze ni holdout.
La etapa `bootstrap` crea los objetos base y despliega las cinco definiciones
de procedimientos antes de cualquier invocación.

## Garantías del diseño

- **Orden real.** No se construyen features antes de verificar la carga: `M1_BUILD_DATASET`
  se niega con staging vacío y el orquestador se detiene si las filas cargadas no coinciden
  con el manifiesto.
- **Sin fuga de TEST en el ajuste.** `M1_FIT` lee `M1_FIT_INPUT`, una vista que excluye TEST.
  Ya no existe el patrón de calcular métricas con `PHASE IN ('VALIDATION','TEST')` y
  descartarlas después: las etiquetas de prueba no se leen.
- **Puerta ejecutable.** `M1_QUALITY_GATE` distingue candidatos de pares elegibles: una
  etiqueta ausente es una exclusión cuantificada; un duplicado, un nulo de feature o un
  conteo que no reconcilia con el manifiesto son fallos y detienen el flujo. `M1_FIT`
  exige un pase de la versión actual de la puerta, ligado al SHA del extracto y
  a la huella efectiva de TRAIN/VALIDATION. El control de TEST compara huella y
  conteos de integridad; no calcula métricas predictivas.
- **Evidencia preservada.** `M1_FREEZE`, `M1_RUNS`, `M1_METRICS`, `M1_ARTIFACTS` y
  `M1_HOLDOUT_EVALS` se crean con `IF NOT EXISTS` y solo reciben `INSERT`. Una segunda
  corrida agrega filas; no reemplaza la configuración congelada.
- **Una sola evaluación final.** Solo el ejecutor I1 asignado puede abrir TEST.
  Una transacción actualiza la fila de bloqueo y registra la reserva antes de
  puntuar. No depende de la clave primaria declarativa. Si falla después de
  reservar, no reintentar: conservar la reserva y reconciliar la evidencia.
  Las reproducciones exigen una evaluación final con informe y QID, un ID de
  auditoría nuevo y el mismo artefacto y grilla congelados. No cambian la
  decisión tomada en VALIDATION.
- **Sin fechas inventadas.** `M1_PHASES` guarda cohortes y meses, no calendario.
- **El manifiesto no prueba el contenido.** El `SHA256` registrado acredita qué
  se registró, no que la tabla mutable siga igual. Antes de congelar se comparan
  los agregados del manifiesto (filas, entidades, nulos, ceros, suma, periodos)
  contra `M1_STG_SAVINGS`; si no coinciden, no se congela. La consulta está en
  `sql/m2/20_verify_savings_interface.sql` porque opera sobre la misma tabla.
- **Artefacto histórico y guardas nuevas.** El artefacto de `m1-fit-2` se
  reconcilió con la forma exacta de configuración que su versión hasheó: esa
  forma no incluía `fit_input_hash`. La congelación no le atribuye una huella de
  entrada que no registró; guarda la identidad efectiva verificada en el momento
  del freeze y la etiqueta `VERIFIED_AT_FREEZE_ONLY`, distinta de
  `RECORDED_AT_FIT_TIME` para los ajustes nuevos. No se reajusta nada.


## Secuencia (cuando esté autorizado)

```
python scripts/m1_remote.py --stage all \
    --dataset-version m1-liab-v1 --file <ruta>/m1_liabilities_savings.csv.gz \
    --sha256 81070218dbae0d14185456e6511b6e19f72748eba706de0885fb67f73c5756d1 \
    --authorization "<referencia I2>" --protocol-variant ORDINAL_B

python scripts/m1_remote.py --stage freeze ... --freeze-config <config_hash> \
    --freeze-run-id <fit_run_id> --freeze-artifact-version <model_version> \
    --freeze-by <assigned_executor>

python scripts/m1_remote.py --stage holdout ... --holdout-freeze <config_hash>
```

Para M1 existente, recuperar el `config_hash`, el run y el artefacto de la evidencia;
**no repetir `all`, la ingesta ni el ajuste**. Verificar costo cero, ausencia de uso
previo de TEST y autorización antes de freeze y holdout. El resultado final es
diagnóstico y no revoca la preferencia por persistencia en VALIDATION.
