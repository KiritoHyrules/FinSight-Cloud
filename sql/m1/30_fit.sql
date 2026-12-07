-- M1: reproducible fit and evaluation executed inside Snowflake.
-- The estimator and the metric are the ones frozen in the card: univariate OLS on the
-- approved feature projection, with a persistence baseline on the identical population,
-- primary metric MAE.
--
-- Guards enforced here, not in prose:
--   * DATE_VERIFIED is refused while no verified calendar dates exist. The ordinal
--     regime cannot silently claim temporal generalization.
--   * The holdout is unreachable unless a matching row already exists in M1_FREEZE.
--     Freezing happens before the TEST partition is read, not after.
--   * Model and baseline are scored on the same rows, and coverage is reported.

USE ROLE R_BI_ANALYST;
USE WAREHOUSE WH_PC4;
USE DATABASE EXAMEN_G9;
USE SCHEMA DEV_I1;

ALTER SESSION SET QUERY_TAG = 'FINSIGHT_I1_M1_FIT_DDL';

CREATE OR REPLACE TABLE M1_FREEZE (
  CONFIG_HASH     TEXT NOT NULL PRIMARY KEY,
  DATASET_VERSION TEXT NOT NULL,
  FEATURE_COLUMN  TEXT NOT NULL,
  PROTOCOL        TEXT NOT NULL,
  PRIMARY_METRIC  TEXT NOT NULL,
  FROZEN_AT       TIMESTAMP_NTZ NOT NULL,
  FROZEN_BY       TEXT NOT NULL,
  NOTES           TEXT
);

CREATE OR REPLACE TABLE M1_RUNS (
  RUN_ID          TEXT NOT NULL,
  EXECUTED_AT     TIMESTAMP_NTZ NOT NULL,
  DATASET_VERSION TEXT NOT NULL,
  CONFIG_HASH     TEXT NOT NULL,
  PROCEDURE_VERSION TEXT NOT NULL,
  PROTOCOL        TEXT NOT NULL,
  USE_STATUS      TEXT NOT NULL,
  HOLDOUT_READ    BOOLEAN NOT NULL,
  N_TRAIN         NUMBER,
  N_VALIDATION    NUMBER,
  N_TEST          NUMBER,
  SLOPE           FLOAT,
  INTERCEPT       FLOAT,
  QUERY_ID        TEXT
);

CREATE OR REPLACE TABLE M1_METRICS (
  RUN_ID          TEXT NOT NULL,
  PHASE           TEXT NOT NULL,
  SEGMENT         TEXT,
  N               NUMBER,
  MODEL_MAE       FLOAT,
  PERSISTENCE_MAE FLOAT
);

CREATE OR REPLACE TABLE M1_ARTIFACTS (
  RUN_ID        TEXT NOT NULL,
  MODEL_VERSION TEXT NOT NULL,
  ARTIFACT      VARIANT NOT NULL
);

CREATE OR REPLACE PROCEDURE M1_FIT(
  DATASET_VERSION STRING,
  FEATURE_COLUMN  STRING,
  PROTOCOL        STRING,
  EVALUATE_HOLDOUT BOOLEAN
)
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
AS
$$
import hashlib
import json

PROCEDURE_VERSION = 'm1-fit-1'
PRIMARY_METRIC = 'MAE'
ALLOWED = ('ORDINAL_EXPERIMENTAL', 'DATE_VERIFIED')


def run(session, dataset_version, feature_column, protocol, evaluate_holdout):
    if protocol not in ALLOWED:
        raise ValueError('Unknown protocol: ' + str(protocol))
    if protocol == 'DATE_VERIFIED':
        raise ValueError(
            'DATE_VERIFIED is refused: the source has no verifiable calendar dates. '
            'Run ORDINAL_EXPERIMENTAL and report the limit; do not simulate dates.'
        )
    if not feature_column:
        raise ValueError('A single approved feature column is required.')

    config = {
        'model_task': 'M1',
        'protocol': protocol,
        'dataset_version': dataset_version,
        'feature_columns': [feature_column],
        'primary_metric': PRIMARY_METRIC,
        'estimator': 'univariate_ols_with_persistence_baseline',
        'procedure_version': PROCEDURE_VERSION,
        'phase_map': {'TRAIN': [1, 2, 3, 4, 5, 6],
                      'VALIDATION': [7, 8],
                      'TEST': [9]},
    }
    digest = hashlib.sha256(
        json.dumps(config, sort_keys=True).encode('utf-8')
    ).hexdigest()

    # ---- fit on TRAIN only -------------------------------------------------
    stats = session.sql(
        """
        WITH t AS (
          SELECT X, Y FROM M1_EVALUATION WHERE PHASE = 'TRAIN'
        ), m AS (
          SELECT COUNT(*) AS N, AVG(X) AS AX, AVG(Y) AS AY FROM t
        )
        SELECT m.N, m.AX, m.AY,
               SUM((t.X - m.AX) * (t.Y - m.AY)) AS SXY,
               SUM((t.X - m.AX) * (t.X - m.AX)) AS SXX
        FROM t CROSS JOIN m
        GROUP BY m.N, m.AX, m.AY
        """,
        params=[],
    ).collect()[0].as_dict()

    n_train = int(stats['N'] or 0)
    if n_train < 2:
        raise ValueError('Need at least two eligible TRAIN rows to fit the model.')
    sxx = float(stats['SXX'] or 0.0)
    if sxx == 0.0:
        raise ValueError('TRAIN feature has no variance; the fit is undefined.')
    slope = float(stats['SXY']) / sxx
    intercept = float(stats['AY']) - slope * float(stats['AX'])

    # ---- holdout gate -----------------------------------------------------
    if evaluate_holdout:
        frozen = session.sql(
            'SELECT CONFIG_HASH, PRIMARY_METRIC FROM M1_FREEZE WHERE CONFIG_HASH = ?',
            params=[digest],
        ).collect()
        if not frozen:
            raise ValueError(
                'Holdout refused: no matching row in M1_FREEZE for config hash '
                + digest + '. Freeze the configuration before touching TEST.'
            )
        if frozen[0].as_dict()['PRIMARY_METRIC'] != PRIMARY_METRIC:
            raise ValueError('Frozen primary metric does not match the implementation.')

    phases = ['VALIDATION']
    if evaluate_holdout:
        phases.append('TEST')

    # ---- metrics on the same population for model and baseline ------------
    rows = session.sql(
        """
        SELECT PHASE, SEGMENT, COUNT(*) AS N,
               AVG(ABS(? * X + ? - Y)) AS MODEL_MAE,
               AVG(ABS(X - Y))          AS PERSISTENCE_MAE
        FROM M1_EVALUATION
        WHERE PHASE IN ('VALIDATION', 'TEST')
        GROUP BY GROUPING SETS ((PHASE), (PHASE, SEGMENT))
        ORDER BY PHASE, SEGMENT NULLS FIRST
        """,
        params=[slope, intercept],
    ).collect()

    run_id = session.sql('SELECT UUID_STRING()').collect()[0][0]
    query_id = session.sql('SELECT LAST_QUERY_ID()').collect()[0][0]
    use_status = 'EXPERIMENTAL'

    counts = {phase: 0 for phase in ('TRAIN', 'VALIDATION', 'TEST')}
    for row in session.sql(
        "SELECT PHASE, COUNT(*) AS N FROM M1_EVALUATION GROUP BY PHASE"
    ).collect():
        counts[row.as_dict()['PHASE']] = int(row.as_dict()['N'])

    session.sql(
        """
        INSERT INTO M1_RUNS (RUN_ID, EXECUTED_AT, DATASET_VERSION, CONFIG_HASH,
                             PROCEDURE_VERSION, PROTOCOL, USE_STATUS, HOLDOUT_READ,
                             N_TRAIN, N_VALIDATION, N_TEST, SLOPE, INTERCEPT, QUERY_ID)
        VALUES (?, SYSDATE(), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        params=[run_id, dataset_version, digest, PROCEDURE_VERSION, protocol, use_status,
                bool(evaluate_holdout), counts['TRAIN'], counts['VALIDATION'],
                counts['TEST'] if evaluate_holdout else 0, slope, intercept, query_id],
    ).collect()

    emitted = []
    for row in rows:
        record = row.as_dict()
        phase = record['PHASE']
        if phase == 'TEST' and not evaluate_holdout:
            continue
        session.sql(
            """
            INSERT INTO M1_METRICS (RUN_ID, PHASE, SEGMENT, N, MODEL_MAE, PERSISTENCE_MAE)
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            params=[run_id, phase, record['SEGMENT'], int(record['N']),
                    float(record['MODEL_MAE']), float(record['PERSISTENCE_MAE'])],
        ).collect()
        emitted.append({k: record[k] for k in
                        ('PHASE', 'SEGMENT', 'N', 'MODEL_MAE', 'PERSISTENCE_MAE')})

    model_version = 'm1-ols-{}-{}-{}'.format(dataset_version, digest[:12], PROCEDURE_VERSION)
    artifact = {
        'model_task': 'M1',
        'model_version': model_version,
        'dataset_version': dataset_version,
        'feature_columns': [feature_column],
        'slope': slope,
        'intercept': intercept,
        'config_hash': digest,
        'protocol': protocol,
        'use_status': use_status,
        'holdout_evaluated': bool(evaluate_holdout),
        'procedure_version': PROCEDURE_VERSION,
    }
    session.sql(
        'INSERT INTO M1_ARTIFACTS (RUN_ID, MODEL_VERSION, ARTIFACT) SELECT ?, ?, PARSE_JSON(?)',
        params=[run_id, model_version, json.dumps(artifact, sort_keys=True)],
    ).collect()

    return json.dumps({
        'run_id': run_id,
        'config_hash': digest,
        'model_version': model_version,
        'slope': slope,
        'intercept': intercept,
        'use_status': use_status,
        'holdout_read': bool(evaluate_holdout),
        'counts': counts,
        'metrics': emitted,
    }, sort_keys=True)
$$;

-- Pre-flight convenience: the freeze row must be inserted by a human decision, before
-- the holdout is read. The value is printed by a validation-only run.
-- INSERT INTO M1_FREEZE (CONFIG_HASH, DATASET_VERSION, FEATURE_COLUMN, PROTOCOL,
--                        PRIMARY_METRIC, FROZEN_AT, FROZEN_BY, NOTES)
-- VALUES ('<hash printed by M1_FIT with EVALUATE_HOLDOUT => FALSE>',
--         '<dataset_version>', 'SAVINGS_LAG0', 'ORDINAL_EXPERIMENTAL', 'MAE',
--         SYSDATE(), 'ADOLFO_CANALES', 'Frozen before opening the reserved partition.');
