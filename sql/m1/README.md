# sql/m1

DDL y procedimiento de M1. **Nada de esto se ejecutó todavía**: la carga persistente en
`EXAMEN_G9.DEV_I1` espera la autorización de I2.

Orden estricto:

| Archivo | Qué hace |
|---|---|
| `10_stage.sql` | File format GZIP/CSV, stage y tabla `M1_STG_SAVINGS` con PK `(ID, PERIOD, MONTH)` |
| `20_dataset.sql` | `M1_PARTITIONS`, `M1_FEATURES`, `M1_LABELS`, vista `M1_EVALUATION` y gate `M1_QUALITY` |
| `30_fit.sql` | Tablas `M1_RUNS/M1_METRICS/M1_ARTIFACTS/M1_FREEZE` y procedimiento `M1_FIT` |

Driver: `scripts/m1_remote.py` (verifica hash y exige referencia de autorización).

## Garantías del diseño

- **Etiquetas separadas físicamente.** `M1_FEATURES` no contiene el objetivo; la unión vive
  solo en `M1_EVALUATION`, que únicamente leen ajuste y evaluación.
- **Sin fechas inventadas.** `M1_PARTITIONS` guarda ordinal de negocio, no calendario.
- **Freeze real.** `M1_FIT(..., evaluate_holdout => TRUE)` falla si no existe una fila en
  `M1_FREEZE` con el `config_hash` calculado. El hash se obtiene con
  `evaluate_holdout => FALSE` y se congela con una decisión humana.
- **Regímenes separados en el motor.** `PROTOCOL = 'DATE_VERIFIED'` se rechaza: hoy no hay
  fechas verificables y no se simulan.
- **Misma población.** Modelo y persistencia se puntúan en la misma consulta y sobre las
  mismas filas elegibles; la cobertura se lee de `M1_QUALITY`.

## Secuencia de ejecución (cuando esté autorizado)

```
snow sql -c finsight_i1_rsa -f sql/m1/10_stage.sql
snow sql -c finsight_i1_rsa -f sql/m1/20_dataset.sql
snow sql -c finsight_i1_rsa -f sql/m1/30_fit.sql
PUT file://<ruta>/m1_liabilities_savings.csv.gz @M1_STG_SAVINGS_STAGE AUTO_COMPRESS=FALSE;
COPY INTO M1_STG_SAVINGS (PERIOD, MONTH, ID, SAVINGS_INDEX) FROM (...);
SELECT * FROM M1_QUALITY;                       -- revisar antes de ajustar
CALL M1_FIT('<dataset_version>', 'SAVINGS_LAG0', 'ORDINAL_EXPERIMENTAL', FALSE);
```

El último `CALL` imprime el `config_hash`. Se inserta en `M1_FREEZE` y solo entonces se
llama con `TRUE`. Congelar después de mirar TEST anularía la prueba.
