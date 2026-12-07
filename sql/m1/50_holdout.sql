-- M1 / reserved evaluation. A separate operation, by construction.
--
-- It does not fit. It loads the already frozen artifact, scores TEST once, and refuses
-- a second selection pass on the same configuration. An audit reproduction is allowed,
-- but only with an explicit identifier, and it cannot alter the artifact or the freeze.
--
-- There is no code path here that updates SLOPE or INTERCEPT.

USE ROLE R_BI_ANALYST;
USE WAREHOUSE WH_PC4;
USE DATABASE EXAMEN_G9;
USE SCHEMA DEV_I1;

ALTER SESSION SET QUERY_TAG = 'FINSIGHT_I1_M1_HOLDOUT_DDL';

CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I1.M1_EVALUATE_HOLDOUT(
  DATASET_VERSION STRING,
  CONFIG_HASH     STRING,
  AUDIT_ID        STRING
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
import math

PROCEDURE_VERSION = 'm1-holdout-2'


def run(session, dataset_version, config_hash, audit_id):
    executor = session.sql('SELECT CURRENT_USER()').collect()[0][0]
    owner = session.sql(
        'SELECT EXECUTOR FROM EXAMEN_G9.DEV_I1.M1_RESERVATION_LOCK WHERE SLOT = 1',
    ).collect()
    if len(owner) != 1 or owner[0][0] != executor:
        raise ValueError('Only the assigned executor may open the M1 holdout.')
    freeze = session.sql(
        'SELECT * FROM EXAMEN_G9.DEV_I1.M1_FREEZE WHERE CONFIG_HASH = ?',
        params=[config_hash],
    ).collect()
    if len(freeze) != 1:
        raise ValueError('Holdout requires exactly one matching freeze.')
    frozen = freeze[0].as_dict()
    if frozen['DATASET_VERSION'] != dataset_version:
        raise ValueError('Freeze belongs to dataset ' + str(frozen['DATASET_VERSION']))

    try:
        envelope = json.loads(frozen['NOTES'])
        snapshot = envelope['snapshot']
        canonical = json.dumps(snapshot, sort_keys=True, allow_nan=False).encode('utf-8')
        config = snapshot['config']
        if (envelope['sha256'] != hashlib.sha256(canonical).hexdigest()
                or snapshot['schema'] != 'm1-freeze-snapshot/v1'
                or snapshot['config_hash'] != config_hash
                or snapshot['artifact_version'] != frozen['ARTIFACT_VERSION']
                or config['dataset_version'] != dataset_version
                or config['dataset_hash'] != frozen['DATASET_HASH']
                or config['protocol_variant'] != frozen['PROTOCOL_VARIANT']
                or config['procedure_version'] != frozen['CODE_VERSION']):
            raise ValueError('Snapshot does not match its freeze.')
        slope, intercept = float(snapshot['slope']), float(snapshot['intercept'])
        if not (math.isfinite(slope) and math.isfinite(intercept)):
            raise ValueError('Non-finite frozen coefficients.')
        test_grid = [window for window in snapshot['grid'] if window[1] == 'TEST']
        if not test_grid:
            raise ValueError('No frozen TEST grid.')
    except (KeyError, TypeError, ValueError) as exc:
        raise ValueError('Holdout requires a verified freeze snapshot.') from exc

    matches = session.sql(
        """
        SELECT 1 FROM EXAMEN_G9.DEV_I1.M1_MANIFEST m
        JOIN EXAMEN_G9.DEV_I1.M1_FIT_INPUT_IDENTITY i ON i.PROTOCOL_VARIANT = ?
        WHERE m.DATASET_VERSION = ? AND m.SHA256 = ? AND i.INPUT_HASH = ?
        """,
        params=[config['protocol_variant'], dataset_version, config['dataset_hash'],
                snapshot['fit_input_hash']],
    ).collect()
    if len(matches) != 1:
        raise ValueError('The dataset identity drifted after freeze.')
    audit = '' if audit_id is None else str(audit_id).strip()
    if audit_id is not None and not audit:
        raise ValueError('An audit reproduction needs a non-empty identifier.')
    purpose = 'AUDIT_REPRODUCTION' if audit else 'SELECTION'
    run_id = session.sql('SELECT UUID_STRING()').collect()[0][0]
    reserve(session, dataset_version, config_hash, config['protocol_variant'],
            purpose, audit or 'SELECTION', run_id)

    metrics = session.sql(
        """
        WITH grid AS (
          SELECT g.VALUE[0]::NUMBER AS PERIOD, g.VALUE[2]::NUMBER AS LO, g.VALUE[3]::NUMBER AS HI
          FROM TABLE(FLATTEN(INPUT => PARSE_JSON(?))) g
        ), scores AS (
          SELECT f.ID, f.PERIOD, f.PREDICTION_MONTH, f.SEGMENT,
                 f.SAVINGS_LAG0 AS X, l.TARGET_SAVINGS AS Y,
                 ? * f.SAVINGS_LAG0 + ? AS ESTIMATE
          FROM EXAMEN_G9.DEV_I1.M1_FEATURES f
          JOIN grid ON grid.PERIOD = TO_NUMBER(SPLIT_PART(f.PERIOD, '_', 2))
            AND f.PREDICTION_MONTH BETWEEN grid.LO AND grid.HI
          LEFT JOIN EXAMEN_G9.DEV_I1.M1_LABELS l
            ON l.PERIOD = f.PERIOD AND l.ID = f.ID AND l.TARGET_MONTH = f.PREDICTION_MONTH + 1
        ), errors AS (
          SELECT *, ABS(ESTIMATE - Y) AS OLS_ERROR, ABS(X - Y) AS BASELINE_ERROR
          FROM scores
        )
        SELECT SEGMENT, COUNT(*) AS CANDIDATES, COUNT(Y) AS N,
               TO_VARCHAR(COUNT(*)) || ':' ||
                 TO_VARCHAR(HASH_AGG(ID, PERIOD, PREDICTION_MONTH, X, Y, SEGMENT)) AS INPUT_HASH,
               AVG(OLS_ERROR) AS MODEL_MAE, AVG(BASELINE_ERROR) AS PERSISTENCE_MAE,
               TO_JSON(MAX_BY(OBJECT_CONSTRUCT(
                 'segment', SEGMENT, 'observed', Y, 'ols', ESTIMATE, 'persistence', X,
                 'ols_error', OLS_ERROR, 'persistence_error', BASELINE_ERROR),
                 OLS_ERROR - BASELINE_ERROR)) AS OLS_LOSS_EXAMPLE,
               TO_JSON(MIN_BY(OBJECT_CONSTRUCT(
                 'segment', SEGMENT, 'observed', Y, 'ols', ESTIMATE, 'persistence', X,
                 'ols_error', OLS_ERROR, 'persistence_error', BASELINE_ERROR),
                 OLS_ERROR - BASELINE_ERROR)) AS PERSISTENCE_LOSS_EXAMPLE
        FROM errors
        GROUP BY GROUPING SETS ((SEGMENT), ())
        """,
        params=[json.dumps(test_grid), slope, intercept],
    ).collect()

    overall, per_segment = None, []
    for row in metrics:
        record = row.as_dict()
        candidates = int(record['CANDIDATES'])
        record['coverage'] = int(record['N']) / candidates if candidates else None
        identity = record.pop('INPUT_HASH')
        if record['SEGMENT'] is None:
            if identity != snapshot['test_input_hash']:
                raise ValueError('Frozen TEST input drifted. The reservation is retained.')
            overall = record
        else:
            record.pop('OLS_LOSS_EXAMPLE')
            record.pop('PERSISTENCE_LOSS_EXAMPLE')
            per_segment.append(record)
    if overall is None or int(overall['N'] or 0) == 0:
        raise ValueError('No eligible TEST rows; the holdout cannot be scored.')

    acceptance = snapshot['validation_decision']
    session_id = session.sql('SELECT CURRENT_SESSION()').collect()[0][0]
    # A procedure cannot set its own query tag (ALTER SESSION is rejected inside one);
    # the caller tags the session and this records the tag actually in force.
    query_tag = session.sql('SELECT CURRENT_QUERY_TAG()').collect()[0][0] or None

    session.sql(
        """
        INSERT INTO EXAMEN_G9.DEV_I1.M1_RUNS
          (RUN_ID, EXECUTED_AT, DATASET_VERSION, CONFIG_HASH, PROCEDURE_VERSION,
           PROTOCOL, PROTOCOL_VARIANT, USE_STATUS, PHASE_EVALUATED, HOLDOUT_READ,
           N_TRAIN, N_VALIDATION, N_TEST, SLOPE, INTERCEPT, SESSION_ID, QUERY_TAG)
        VALUES (?, SYSDATE(), ?, ?, ?, ?, ?, 'EXPERIMENTAL', 'TEST', TRUE,
                NULL, NULL, ?, ?, ?, ?, ?)
        """,
        params=[run_id, dataset_version, config_hash, PROCEDURE_VERSION,
                frozen['PROTOCOL'], frozen['PROTOCOL_VARIANT'], int(overall['N']),
                slope, intercept, session_id, query_tag],
    ).collect()

    session.sql(
        """
        INSERT INTO EXAMEN_G9.DEV_I1.M1_METRICS
          (RUN_ID, PHASE, SEGMENT, N, MODEL_MAE, PERSISTENCE_MAE, ACCEPTANCE)
        VALUES (?, 'TEST', NULL, ?, ?, ?, ?)
        """,
        params=[run_id, int(overall['N']), float(overall['MODEL_MAE']),
                float(overall['PERSISTENCE_MAE']), acceptance],
    ).collect()
    for record in per_segment:
        session.sql(
            """
            INSERT INTO EXAMEN_G9.DEV_I1.M1_METRICS
              (RUN_ID, PHASE, SEGMENT, N, MODEL_MAE, PERSISTENCE_MAE, ACCEPTANCE)
            VALUES (?, 'TEST', ?, ?, ?, ?, ?)
            """,
            params=[run_id, record['SEGMENT'], int(record['N']),
                    None if record['MODEL_MAE'] is None else float(record['MODEL_MAE']),
                    None if record['PERSISTENCE_MAE'] is None else float(record['PERSISTENCE_MAE']),
                    acceptance],
        ).collect()

    report = json.dumps({
        'run_id': run_id,
        'purpose': purpose,
        'audit_id': audit if audit else None,
        'config_hash': config_hash,
        'artifact_version': frozen['ARTIFACT_VERSION'],
        'fit_run_id': snapshot['fit_run_id'],
        'n_test': int(overall['N']),
        'test': {
            'model_mae': float(overall['MODEL_MAE']),
            'persistence_mae': float(overall['PERSISTENCE_MAE']),
            'validation_decision': acceptance,
            'coverage': overall['coverage'],
            'candidates': overall['CANDIDATES'],
            'by_segment': per_segment,
            'error_examples': [json.loads(overall['OLS_LOSS_EXAMPLE']),
                               json.loads(overall['PERSISTENCE_LOSS_EXAMPLE'])],
        },
    }, sort_keys=True, default=str)
    session.sql(
        'INSERT INTO EXAMEN_G9.DEV_I1.M1_HOLDOUT_REPORTS (RUN_ID, REPORT) SELECT ?, PARSE_JSON(?)',
        params=[run_id, report],
    ).collect()
    return report


def reserve(session, dataset_version, config_hash, variant, purpose, audit_id, run_id):
    # Commit the claim *before* reading TEST. A failed or interrupted scoring
    # attempt cannot automatically reopen the reserved partition.
    session.sql('BEGIN TRANSACTION').collect()
    try:
        updated = session.sql(
            'UPDATE EXAMEN_G9.DEV_I1.M1_RESERVATION_LOCK SET REVISION = REVISION + 1 '
            'WHERE SLOT = 1 AND EXECUTOR = CURRENT_USER()',
        ).collect()
        if len(updated) != 1 or int(updated[0][0]) != 1:
            raise ValueError('Expected exactly one reservation lock row.')
        prior = session.sql(
            """
            SELECT e.RUN_ID, e.CONFIG_HASH, e.PURPOSE, e.AUDIT_ID FROM EXAMEN_G9.DEV_I1.M1_HOLDOUT_EVALS e
            WHERE e.CONFIG_HASH = ? OR EXISTS (
              SELECT 1 FROM EXAMEN_G9.DEV_I1.M1_FREEZE f WHERE f.CONFIG_HASH = e.CONFIG_HASH
                AND f.DATASET_VERSION = ? AND f.PROTOCOL_VARIANT = ?
            )
            """,
            params=[config_hash, dataset_version, variant],
        ).collect()
        selections = [row for row in prior if row[2] == 'SELECTION']
        if purpose == 'SELECTION':
            if selections or session.sql(
                """
                SELECT 1 FROM EXAMEN_G9.DEV_I1.M1_RUNS WHERE DATASET_VERSION = ?
                  AND PROTOCOL_VARIANT = ? AND (HOLDOUT_READ OR PHASE_EVALUATED = 'TEST')
                LIMIT 1
                """,
                params=[dataset_version, variant],
            ).collect():
                raise ValueError('TEST already reserved or used for this dataset and protocol.')
        else:
            if len(selections) != 1 or selections[0][1] != config_hash or not session.sql(
                """
                SELECT 1 FROM EXAMEN_G9.DEV_I1.M1_HOLDOUT_REPORTS h
                JOIN EXAMEN_G9.DEV_I1.M1_CALL_EVIDENCE e
                  ON h.RUN_ID = e.RUN_ID AND e.STAGE = 'holdout'
                WHERE h.RUN_ID = ? AND NULLIF(TRIM(e.CALL_QUERY_ID), '') IS NOT NULL
                """,
                params=[selections[0][0]] if selections else [None],
            ).collect():
                raise ValueError('Audit requires one completed and evidenced final evaluation.')
            if any(row[2] == purpose and row[3] == audit_id for row in prior):
                raise ValueError('Audit identifier has already been used.')
        session.sql(
            """
            INSERT INTO EXAMEN_G9.DEV_I1.M1_HOLDOUT_EVALS (CONFIG_HASH, PURPOSE, AUDIT_ID, RUN_ID)
            VALUES (?, ?, ?, ?)
            """,
            params=[config_hash, purpose, audit_id, run_id],
        ).collect()
        session.sql('COMMIT').collect()
    except Exception:
        session.sql('ROLLBACK').collect()
        raise
$$;
