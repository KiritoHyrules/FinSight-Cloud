# M1 reserved evaluation
Branch: `feat/M1-preflight` · Delivery: existing PR #3, cross-review before merge.
Runner: `python -m unittest discover -s tests` plus SQL procedure checks and authorized Snowflake verification.

## Specs

- S1. “El flujo all debe detenerse después de VALIDATION. No debe congelar automáticamente.” “La operación freeze independiente debe aceptar explícitamente un config_hash y una identidad concreta del artefacto previamente ajustado.”
- S2. “Verifica que el ajuste independiente no pueda saltarse un quality gate exitoso y vigente para la misma versión y huella del dataset.” “El bootstrap desde un esquema limpio debe desplegar las definiciones de todos los procedimientos antes de invocarlos.”
- S3. “El freeze debe vincular inequívocamente: Dataset y huella efectiva. Grilla exacta de cohortes y límites de mes. Protocolo. Configuración. Criterio de aceptación. Versión del código. Run y artefacto seleccionado. Coeficientes congelados.”
- S4. “El holdout debe utilizar la grilla congelada o comprobar rigurosamente su huella antes de ejecutar. No debe depender silenciosamente de una grilla mutable.” “Implementa una protección efectiva de ejecución única para la evaluación de selección. No consideres suficiente una PRIMARY KEY declarativa ni un COUNT seguido de INSERT.” “Para este MVP, utiliza un único ejecutor autorizado y una guarda de serialización verificable. No introduzcas infraestructura adicional.”
- S5. “Conserva las siete ejecuciones anteriores. Verifica su equivalencia y selecciona un run concreto con evidencia completa. No borres ni reemplaces los anteriores.” “Conserva la captura del query ID real desde el llamador. No vuelvas a introducir ALTER SESSION dentro de procedimientos con derechos del propietario.” “Distingue una evaluación final de una reproducción de auditoría. Las reproducciones utilizan el mismo artefacto y no permiten reajustar decisiones.”
- S6. “No repitas la ingesta ni el entrenamiento.” Run TEST once only after successful checks, scope and no cost are confirmed, TEST remains reserved, and the existing frozen artifact is unambiguous. Compare identical population, global and segment MAE, coverage and two errors; keep full evidence private.

## Tasks

- T1 · S1 · inline CLI and regression · done; committed with the complete guard set.
- T2 · S2–S5 · inline SQL with independent verification · done: the verifier's three blockers were corrected in one batch and rechecked (label-less TEST segment keeps zero coverage and null MAE without throwing; the fit digest now pins `fit_input_hash`; a blank `--audit-id` is refused). Regression tests: `tests/test_m1_sql_guards.py`, 8 OK.
- T3 · S5–S6 · cloud verification and one reserved evaluation, with explicit cost and readiness gates · **done** under `GH-ISSUE-4 / 2026-12-07-computo-cierre-M1`: guards deployed, content verified, artifact frozen, one reserved evaluation, results and matrices published. No reload, no retrain.


## Log

- L1 (2026-12-07): “La decisión es conservar el modelo M1 existente. No desarrollar una segunda iteración ni modificar las features después de observar VALIDATION.” “No repitas la ingesta ni el entrenamiento.”
- G1 integrated at `aa57d3f7a6330f1bb070163321a795b06a27d895`. D1 PR #2 is against `main` and awaiting cross-review. Ordinal extension PR #7 is separate. PR #3 now describes the observed cloud run.
- Observed RED: `all` reached freeze in two tests; clean bootstrap only deployed one script; standalone freeze could not accept a concrete identity; procedure handler attempted fit access without a gate; holdout handler reached internal evidence without an executor check.
- Observed GREEN: 60 local tests, four Python SQL bodies compile, and `git diff --check` passed. Committed as `e608736` and pushed to PR #3. Transactional locking and owner-rights behavior have not been tested in Snowflake.
- Risk: items 1, 2 and 4 (one-time evidence, executor enforcement, reservation serialization). I2 confirmation of zero cost and scope requested in Issue #4. No cloud writes, training or TEST in this work.
- (2026-12-07) Directive: the historical artifact must be reconcilable with the new guards without retraining, and no control may be attributed retroactively. `41_freeze.sql` now rebuilds the exact `m1-fit-2` configuration shape (no `fit_input_hash`), verifies that digest, and records the effective input as a later verification (`fit_input_provenance = VERIFIED_AT_FREEZE_ONLY`); new fits are `RECORDED_AT_FIT_TIME` and must carry the input inside the digest. Four tests pin both paths. Commit `be0a6ab`.
- (2026-12-07) Directive: the manifest hash alone does not prove the mutable staging table still holds that content. The aggregate fingerprint (rows, entities, nulls, zeros, sum, ids in multiple periods) lives in `sql/m2/20_verify_savings_interface.sql` and gates the freeze.
- (2026-12-07) Executed under I2's compute authorization: guards deployed (QID `01c8e7f8-…e5ee`); gate-2 passed with zero failures (`01c8e7fc-…e65a`); content fingerprint matched exactly; artifact frozen (`01c8e7fd-…bf8e`, provenance `VERIFIED_AT_FREEZE_ONLY`); one reserved evaluation `SELECTION` (`01c8e7fe-…dc3e`, run `39b49fbf…`).
- Observed TEST: n=88 047, coverage 0.992582, model MAE 0.335440 vs persistence 0.311903; POSITIVE_SAVINGS 0.334498 vs 0.320023 (n=85 361); ZERO_SAVINGS 0.365371 vs 0.053834 (n=2 686). Decision `EXPERIMENTAL_BASELINE_PREFERRED` declared on VALIDATION and sustained. `M1_HOLDOUT_EVALS` = 1 reservation, `M1_HOLDOUT_REPORTS` = 1 report.
- Honest note: the gate was re-run to satisfy gate-2 because the earlier execution predates it. That is evidence created now about the current content, not a control retroactively attributed to the fit; the freeze labels it as such.
