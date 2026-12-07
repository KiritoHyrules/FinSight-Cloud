-- M1 / fit. TRAIN for parameters, VALIDATION for the comparison, and nothing else.
--
-- There is no holdout flag here on purpose. The previous design computed TEST metrics
-- and discarded them afterwards, which is not isolation: the labels were read. Here the
-- fit can only see M1_FIT_INPUT, a view that physically excludes TEST.
--
-- Nothing in this file replaces an evidence row.

USE ROLE R_BI_ANALYST;
USE WAREHOUSE WH_PC4;
USE DATABASE EXAMEN_G9;
USE SCHEMA DEV_I1;

ALTER SESSION SET QUERY_TAG = 'FINSIGHT_I1_M1_FIT_DDL';

CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I1.M1_FIT(
  DATASET_VERSION  STRING,
  PROTOCOL_VARIANT STRING,
  FEATURE_COLUMN   STRING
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

PROCEDURE_VERSION = 'm1-fit-3'
REQUIRED_GATE_VERSION = 'm1-gate-2'
PRIMARY_METRIC = 'MAE'
ACCEPTANCE = {
    'phase': 'VALIDATION',
    'primary_metric': 'MAE',
    'comparison': 'model_mae_strictly_below_persistence_mae',
    'population': 'identical eligible rows for model and baseline',
    'if_met': 'EXPERIMENTAL_ADOPTED',
    'if_missed': 'EXPERIMENTAL_BASELINE_PREFERRED',
}


def run(session, dataset_version, protocol_variant, feature_column):
    if feature_column != 'SAVINGS_LAG0':
        raise ValueError('A single approved feature column is required.')
    if protocol_variant not in ('ORDINAL_A', 'ORDINAL_B'):
        raise ValueError('Unknown protocol variant: ' + str(protocol_variant))

    manifest = session.sql(
        'SELECT SHA256 FROM EXAMEN_G9.DEV_I1.M1_MANIFEST WHERE DATASET_VERSION = ?',
        params=[dataset_version],
    ).collect()
    if len(manifest) != 1:
        raise ValueError('Expected one manifest for dataset_version ' + str(dataset_version))
    dataset_hash = manifest[0].as_dict()['SHA256']

    identity_sql = (
        'SELECT INPUT_HASH FROM EXAMEN_G9.DEV_I1.M1_FIT_INPUT_IDENTITY '
        'WHERE PROTOCOL_VARIANT = ?'
    )
    identities = session.sql(identity_sql, params=[protocol_variant]).collect()
    if len(identities) != 1:
        raise ValueError('The quality gate has no current fit input to verify.')
    input_hash = identities[0].as_dict()['INPUT_HASH']
    gate = session.sql(
        """
        SELECT 1 FROM EXAMEN_G9.DEV_I1.M1_GATE_PASSES
        WHERE DATASET_VERSION = ? AND DATASET_HASH = ? AND PROTOCOL_VARIANT = ?
          AND INPUT_HASH = ? AND GATE_VERSION = ?
        LIMIT 1
        """,
        params=[dataset_version, dataset_hash, protocol_variant, input_hash,
                REQUIRED_GATE_VERSION],
    ).collect()
    if not gate:
        raise ValueError('Fit requires a successful quality gate for the current dataset and input.')

    phases = {
        row.as_dict()['PHASE']: row.as_dict()['PERIODS']
        for row in session.sql(
            """
            SELECT PHASE, LISTAGG(PERIOD, ',') WITHIN GROUP (ORDER BY PERIOD) AS PERIODS
            FROM EXAMEN_G9.DEV_I1.M1_PHASES
            WHERE PROTOCOL_VARIANT = ?
            GROUP BY PHASE
            """,
            params=[protocol_variant],
        ).collect()
    }

    config = {
        'model_task': 'M1',
        'protocol': 'ORDINAL_EXPERIMENTAL',
        'protocol_variant': protocol_variant,
        'dataset_version': dataset_version,
        'dataset_hash': dataset_hash,
        'fit_input_hash': input_hash,
        'feature_columns': [feature_column],
        'primary_metric': PRIMARY_METRIC,
        'estimator': 'univariate_ols_with_persistence_baseline',
        'acceptance': ACCEPTANCE,
        'windows': phases,
        'procedure_version': PROCEDURE_VERSION,
    }
    digest = hashlib.sha256(
        json.dumps(config, sort_keys=True).encode('utf-8')
    ).hexdigest()

    # TRAIN only, through the view that cannot see TEST.
    stats = session.sql(
        """
        WITH t AS (
          SELECT X, Y FROM EXAMEN_G9.DEV_I1.M1_FIT_INPUT
          WHERE PROTOCOL_VARIANT = ? AND PHASE = 'TRAIN'
        ), m AS (
          SELECT COUNT(*) AS N, AVG(X) AS AX, AVG(Y) AS AY FROM t
        )
        SELECT m.N, m.AX, m.AY,
               SUM((t.X - m.AX) * (t.Y - m.AY)) AS SXY,
               SUM((t.X - m.AX) * (t.X - m.AX)) AS SXX
        FROM t CROSS JOIN m
        GROUP BY m.N, m.AX, m.AY
        """,
        params=[protocol_variant],
    ).collect()[0].as_dict()

    n_train = int(stats['N'] or 0)
    if n_train < 2:
        raise ValueError('Need at least two eligible TRAIN rows.')
    sxx = float(stats['SXX'] or 0.0)
    if sxx == 0.0:
        raise ValueError('TRAIN feature has no variance; the fit is undefined.')
    slope = float(stats['SXY']) / sxx
    intercept = float(stats['AY']) - slope * float(stats['AX'])

    # VALIDATION only. Same rows for model and baseline, per segment and overall.
    metrics = session.sql(
        """
        SELECT SEGMENT, N, MODEL_MAE, PERSISTENCE_MAE
        FROM (
          SELECT SEGMENT, COUNT(*) AS N,
                 AVG(ABS(? * X + ? - Y)) AS MODEL_MAE,
                 AVG(ABS(X - Y))          AS PERSISTENCE_MAE
          FROM EXAMEN_G9.DEV_I1.M1_FIT_INPUT
          WHERE PROTOCOL_VARIANT = ? AND PHASE = 'VALIDATION'
          GROUP BY GROUPING SETS ((SEGMENT), ())
        )
        """,
        params=[slope, intercept, protocol_variant],
    ).collect()

    overall = None
    per_segment = []
    for row in metrics:
        record = row.as_dict()
        if record['SEGMENT'] is None:
            overall = record
        else:
            per_segment.append(record)
    if overall is None or int(overall['N'] or 0) == 0:
        raise ValueError('No eligible VALIDATION rows; the comparison cannot be made.')
    after = session.sql(identity_sql, params=[protocol_variant]).collect()
    if len(after) != 1 or after[0].as_dict()['INPUT_HASH'] != input_hash:
        raise ValueError('Fit input changed after the quality gate; refusing to record a run.')

    acceptance = (
        ACCEPTANCE['if_met']
        if float(overall['MODEL_MAE']) < float(overall['PERSISTENCE_MAE'])
        else ACCEPTANCE['if_missed']
    )

    run_id = session.sql('SELECT UUID_STRING()').collect()[0][0]
    session_id = session.sql('SELECT CURRENT_SESSION()').collect()[0][0]
    # A procedure cannot tag its own session: ALTER SESSION and Snowpark's
    # session.query_tag both emit one, and Snowflake rejects that statement type
    # inside a procedure. The caller sets the tag; we record the one in force.
    query_tag = session.sql('SELECT CURRENT_QUERY_TAG()').collect()[0][0] or None

    session.sql(
        """
        INSERT INTO EXAMEN_G9.DEV_I1.M1_RUNS
          (RUN_ID, EXECUTED_AT, DATASET_VERSION, CONFIG_HASH, PROCEDURE_VERSION,
           PROTOCOL, PROTOCOL_VARIANT, USE_STATUS, PHASE_EVALUATED, HOLDOUT_READ,
           N_TRAIN, N_VALIDATION, N_TEST, SLOPE, INTERCEPT, SESSION_ID, QUERY_TAG)
        VALUES (?, SYSDATE(), ?, ?, ?, 'ORDINAL_EXPERIMENTAL', ?, 'EXPERIMENTAL',
                'VALIDATION', FALSE, ?, ?, 0, ?, ?, ?, ?)
        """,
        params=[run_id, dataset_version, digest, PROCEDURE_VERSION, protocol_variant,
                n_train, int(overall['N']), slope, intercept, session_id, query_tag],
    ).collect()

    # LAST_QUERY_ID() returns the id of the statement executed before the current one,
    # so reading it right after the evidence insert yields that insert's id. It is
    # returned to the caller rather than written back: M1_RUNS is append-only, and a
    # procedure cannot observe the id of its own CALL from the inside.
    run_insert_query_id = session.sql('SELECT LAST_QUERY_ID()').collect()[0][0]

    session.sql(
        """
        INSERT INTO EXAMEN_G9.DEV_I1.M1_METRICS
          (RUN_ID, PHASE, SEGMENT, N, MODEL_MAE, PERSISTENCE_MAE, ACCEPTANCE)
        VALUES (?, 'VALIDATION', NULL, ?, ?, ?, ?)
        """,
        params=[run_id, int(overall['N']), float(overall['MODEL_MAE']),
                float(overall['PERSISTENCE_MAE']), acceptance],
    ).collect()
    for record in per_segment:
        session.sql(
            """
            INSERT INTO EXAMEN_G9.DEV_I1.M1_METRICS
              (RUN_ID, PHASE, SEGMENT, N, MODEL_MAE, PERSISTENCE_MAE, ACCEPTANCE)
            VALUES (?, 'VALIDATION', ?, ?, ?, ?, ?)
            """,
            params=[run_id, record['SEGMENT'], int(record['N']),
                    float(record['MODEL_MAE']), float(record['PERSISTENCE_MAE']),
                    acceptance],
        ).collect()

    artifact = {
        'model_task': 'M1',
        'dataset_version': dataset_version,
        'dataset_hash': dataset_hash,
        'feature_columns': [feature_column],
        'slope': slope,
        'intercept': intercept,
        'config_hash': digest,
        'config': config,
        'protocol': 'ORDINAL_EXPERIMENTAL',
        'protocol_variant': protocol_variant,
        'use_status': 'EXPERIMENTAL',
        'acceptance': acceptance,
        'procedure_version': PROCEDURE_VERSION,
        'holdout_evaluated': False,
    }
    artifact['model_version'] = 'm1-ols-{}-{}-{}'.format(
        dataset_version, digest[:12], PROCEDURE_VERSION)

    session.sql(
        """
        INSERT INTO EXAMEN_G9.DEV_I1.M1_ARTIFACTS
          (RUN_ID, MODEL_VERSION, CONFIG_HASH, DATASET_HASH, CODE_VERSION, ARTIFACT)
        SELECT ?, ?, ?, ?, ?, PARSE_JSON(?)
        """,
        params=[run_id, artifact['model_version'], digest, dataset_hash,
                PROCEDURE_VERSION, json.dumps(artifact, sort_keys=True)],
    ).collect()

    return json.dumps({
        'run_id': run_id,
        'config_hash': digest,
        'model_version': artifact['model_version'],
        'dataset_hash': dataset_hash,
        'protocol_variant': protocol_variant,
        'use_status': 'EXPERIMENTAL',
        'holdout_read': False,
        'slope': slope,
        'intercept': intercept,
        'n_train': n_train,
        'n_validation': int(overall['N']),
        'validation': {
            'model_mae': float(overall['MODEL_MAE']),
            'persistence_mae': float(overall['PERSISTENCE_MAE']),
            'acceptance': acceptance,
            'by_segment': per_segment,
        },
        'query_tag': query_tag,
        'run_insert_query_id': run_insert_query_id,
    }, sort_keys=True, default=str)
$$;
