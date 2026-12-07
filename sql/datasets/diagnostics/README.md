# D1 remote diagnostic (read-only)

## Dos cosas distintas que este paquete no debe confundir

**1. El diagnóstico histórico ejecutado (acreditado).** El inventario de solo lectura sobre las vistas PIT autorizadas, los cortes accesibles y el extracto recuperado se ejecutó con la identidad de I1 y produjo la evidencia que está en `docs/informe/02_preparacion_temporal.md` (§2.2 a §2.10) y en `docs/matrices/B2_disponibilidad_temporal.csv`. Ese diagnóstico estableció lo que sí se puede afirmar: hay un solo instante de predicción acreditado en la vista heredada, no hay `mature_at`, no hay tres ventanas cronológicas independientes, y el caso testigo muestra el corte anterior excluyendo la corrección tardía y el posterior recuperándola. **F2 queda PARTIAL**: dos instantáneas sobre una corrección real no constituyen la acreditación completa.

**2. El SQL genérico de este directorio (preparado, NO ejecutado).** `d1_preflight.sql` y sus cinco adaptadores no están ligados a objetos autorizados ni corridos en Snowflake. Sus resultados **no están acreditados** y no se usan como evidencia. Correrlo exige aprobación de I2, la copia privada con los adaptadores completos y un destino privado para la evidencia. Que el paquete exista no acredita nada por sí solo.

**Prepared, not executed.** Do not run until I2 confirms free credits and validity, the role and warehouse, all authorized sources, and a private destination for evidence. Verify the input mappings with I2 before applying the queries. No schema creation, data changes, model training, or F2 acceptance is part of this package.

## Run once after approval

Make a private copy of `d1_preflight.sql` outside Git. Prepend five named CTEs inside its existing `WITH` clause, before `predictions`: use reviewed `SELECT` adapters over fully qualified authorized objects. Do not create objects to fit the interface. Filter the source history to the authorized scope in each adapter before its joins. No production object names or partition dates are supplied by this repo.

| Adapter | Columns and grain |
|---|---|
| `D1_INPUT_PREDICTIONS` | `prediction_id`, `entity_key`, `prediction_at`, `target_period`, `horizon`. One candidate at each evidenced accessible prediction instant per entity, target period and horizon. Derive candidates independently from features and labels so missing observations remain measurable. |
| `D1_INPUT_REQUIREMENTS` | `prediction_id`, `source_key`, `feature_period`. One row per required feature slot, including expected periods with no observations. Use a distinct source key for each logical feature. Do not generate requirements solely from observed rows. |
| `D1_INPUT_FEATURES` | `source_key`, `entity_key`, `feature_period`, `available_at`, `cut_access_at`, `feature_value`. One row per historical version; preserve zeros, negatives, NULLs, and tied timestamps. |
| `D1_INPUT_LABELS` | `entity_key`, `target_period`, `horizon`, `available_at`, `cut_access_at`, `mature_at`, `label_value`. One row per label version; use one target definition per run. `mature_at` is the evidenced time at which the target is final enough under the approved definition; leave unknown timestamps NULL. |
| `D1_INPUT_WINDOWS` | `phase`, `starts_at`, `ends_before`, `label_as_of`. One row each for `TRAIN`, `VALIDATION`, `TEST` when justified; use a typed empty SELECT for the first inventory if dates are not yet evidenced. Do not invent boundaries to make the query return eligible rows. |

Use consistent period types, string source and horizon keys, numeric feature and label values, and timestamps normalized to UTC. `available_at` is version availability, not the date of the business event. `cut_access_at` is when that version's cut could actually be consumed by the intended role. If cut access genuinely does not apply to an input, using its evidenced availability in both columns requires I2 agreement. Never substitute query time, the business date, or silent defaults for missing timestamps.

When mapping historical selection views, distinguish the selected snapshot from the original version's cut. The same historical version may appear in several snapshots; verify the cut registry's key and collapse repeated appearances of that **same version** only after proving its identity, not by dropping conflicting versions. Preserve the source grain before any documented aggregation to feature-slot grain (including product where applicable). Publication time alone does not prove historical visibility to the role or target maturity. If visibility is interrupted or withdrawn, do not bind it as indefinitely available using only a first-access timestamp.

After reviewing the private file and the connection context, run one CLI invocation:

```powershell
snow sql --connection finsight_i1 -f "<PRIVATE_PATH_TO_BOUND_DIAGNOSTIC.sql>"
```

Keep raw aggregates, authorization, version/cut, expected vs. observed, and the actual query ID in the authorized location. Publish only a sanitized summary. No credential or OAuth setting changes are needed.

## Interpret the results

- **SOURCE / SOURCE_AVAILABLE_AT:** counts by source, period and evidenced time. Effective availability is the later of version availability and cut access. Rows with missing dates are not usable evidence. Preserve the proof behind each mapping for B2.
- **PREDICTION:** counts by instant and horizon; feature diagnostics count required slots, whereas candidates and reconstructible counts count observations. An eligible version must be visible by the prediction instant; the latest known time wins and ties remain unresolved. `FEATURE_NO_SOURCE_ROW` means no matching row in the scoped input; `FEATURE_NO_ELIGIBLE_VERSION` means at least one matching row, but none had verified availability by the instant. `FEATURE_EXPLICIT_NULL` is a visible row with no value. Zero and negative values are counted separately and are not excluded by this diagnostic. `FEATURE_LATER_ROWS` counts known late versions, not observations.
- **LABEL:** `EXACT_KEY_ROWS` counts raw version matches on entity, target period and horizon; `OTHER_PERIOD_OR_HORIZON_ROWS` shows extra version matches introduced by an entity-only join. In each phase, the latest accessible exact-key label must be unique and mature by `label_as_of`; no fallback to an older label after finding a tie or an immature latest version.
- **PREFLIGHT / WINDOW:** check the chronological plan, ambiguous candidate keys, feature coverage, and phase-specific label readiness and eligible counts. Window end is exclusive; train and validation cutoffs cannot exceed the next phase start. An invalid plan or ambiguous prediction keys yields zero eligible counts. Candidates outside windows are reported, not assigned. A nonzero population is necessary, not sufficient; assess coverage and sample adequacy before ratification.

The three findings can only be corrected once the target key and tie-break rules are evidenced, exclusion and imputation policies are justified, and scoring is bound to a label-free input. Keep the holdout reserved; use only aggregate coverage and eligibility in this diagnostic. F2 still needs the separately evidenced early and later predictions for a real correction.
