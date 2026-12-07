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
import json

PROCEDURE_VERSION = 'm1-holdout-1'


def run(session, dataset_version, config_hash, audit_id):
    freeze = session.sql(
        'SELECT * FROM EXAMEN_G9.DEV_I1.M1_FREEZE WHERE CONFIG_HASH = ?',
        params=[config_hash],
    ).collect()
    if not freeze:
        raise ValueError('Holdout refused: config hash ' + str(config_hash)
                         + ' is not frozen. Freeze the artifact before touching TEST.')
    frozen = freeze[0].as_dict()
    if frozen['DATASET_VERSION'] != dataset_version:
        raise ValueError('Freeze belongs to dataset ' + str(frozen['DATASET_VERSION']))

    artifact_rows = session.sql(
        """
        SELECT MODEL_VERSION, DATASET_HASH, ARTIFACT
        FROM EXAMEN_G9.DEV_I1.M1_ARTIFACTS
        WHERE CONFIG_HASH = ?
        """,
        params=[config_hash],
    ).collect()
    if not artifact_rows:
        raise ValueError('Freeze exists but no artifact was stored for it.')
    artifact_row = artifact_rows[0].as_dict()
    artifact = json.loads(artifact_row['ARTIFACT']) if isinstance(
        artifact_row['ARTIFACT'], str) else artifact_row['ARTIFACT']

    if artifact_row['MODEL_VERSION'] != frozen['ARTIFACT_VERSION']:
        raise ValueError('Frozen artifact version does not match the stored artifact.')
    if artifact_row['DATASET_HASH'] != frozen['DATASET_HASH']:
        raise ValueError('Dataset hash drifted since the freeze; the holdout is not comparable.')

    prior = session.sql(
        """
        SELECT COUNT(*) AS N FROM EXAMEN_G9.DEV_I1.M1_HOLDOUT_EVALS
        WHERE CONFIG_HASH = ? AND PURPOSE = 'SELECTION'
        """,
        params=[config_hash],
    ).collect()[0].as_dict()['N']

    audit = '' if audit_id is None else str(audit_id).strip()
    if audit:
        if int(prior) != 1:
            raise ValueError('An audit reproduction requires the single selection pass first.')
        purpose = 'AUDIT_REPRODUCTION'
    else:
        if int(prior) != 0:
            raise ValueError('This configuration already had its selection pass on TEST. '
                             'Further runs must be audit reproductions with an identifier.')
        purpose = 'SELECTION'

    slope = float(artifact['slope'])
    intercept = float(artifact['intercept'])

    metrics = session.sql(
        """
        SELECT SEGMENT, N, MODEL_MAE, PERSISTENCE_MAE
        FROM (
          SELECT SEGMENT, COUNT(*) AS N,
                 AVG(ABS(? * X + ? - Y)) AS MODEL_MAE,
                 AVG(ABS(X - Y))          AS PERSISTENCE_MAE
          FROM EXAMEN_G9.DEV_I1.M1_EVALUATION
          WHERE PROTOCOL_VARIANT = ? AND PHASE = 'TEST'
          GROUP BY GROUPING SETS ((SEGMENT), ())
        )
        """,
        params=[slope, intercept, frozen['PROTOCOL_VARIANT']],
    ).collect()

    overall, per_segment = None, []
    for row in metrics:
        record = row.as_dict()
        if record['SEGMENT'] is None:
            overall = record
        else:
            per_segment.append(record)
    if overall is None or int(overall['N'] or 0) == 0:
        raise ValueError('No eligible TEST rows; the holdout cannot be scored.')

    acceptance = ('EXPERIMENTAL_ADOPTED'
                  if float(overall['MODEL_MAE']) < float(overall['PERSISTENCE_MAE'])
                  else 'EXPERIMENTAL_BASELINE_PREFERRED')

    run_id = session.sql('SELECT UUID_STRING()').collect()[0][0]
    session_id = session.sql('SELECT CURRENT_SESSION()').collect()[0][0]
    # A procedure cannot set its own query tag (ALTER SESSION is rejected inside one);
    # the caller tags the session and this records the tag actually in force.
    query_tag = session.sql('SELECT CURRENT_QUERY_TAG()').collect()[0][0] or None

    # The one place that enforces single selection at the storage level.
    session.sql(
        """
        INSERT INTO EXAMEN_G9.DEV_I1.M1_HOLDOUT_EVALS
          (CONFIG_HASH, PURPOSE, AUDIT_ID, RUN_ID)
        VALUES (?, ?, ?, ?)
        """,
        params=[config_hash, purpose,
                audit if audit else 'SELECTION', run_id],
    ).collect()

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
                    float(record['MODEL_MAE']), float(record['PERSISTENCE_MAE']),
                    acceptance],
        ).collect()

    return json.dumps({
        'run_id': run_id,
        'purpose': purpose,
        'audit_id': audit if audit else None,
        'config_hash': config_hash,
        'artifact_version': frozen['ARTIFACT_VERSION'],
        'n_test': int(overall['N']),
        'test': {
            'model_mae': float(overall['MODEL_MAE']),
            'persistence_mae': float(overall['PERSISTENCE_MAE']),
            'acceptance': acceptance,
            'by_segment': per_segment,
        },
    }, sort_keys=True, default=str)
$$;
