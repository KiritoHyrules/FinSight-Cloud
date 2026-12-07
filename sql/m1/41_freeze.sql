-- M1 / freeze. A human decision, recorded, not a side effect of fitting.
--
-- The frozen row pins the dataset hash, the code version and the artifact version, so
-- "the configuration we froze" cannot drift from "the model that was scored" without the
-- mismatch becoming visible. One freeze per dataset version: a second one would mean the
-- reserved partition was chosen against, which is the failure this table prevents.

USE ROLE R_BI_ANALYST;
USE WAREHOUSE WH_PC4;
USE DATABASE EXAMEN_G9;
USE SCHEMA DEV_I1;

ALTER SESSION SET QUERY_TAG = 'FINSIGHT_I1_M1_FREEZE_DDL';

CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I1.M1_FREEZE_CONFIG(
  DATASET_VERSION STRING,
  FREEZE_REQUEST  STRING,
  FROZEN_BY       STRING,
  NOTES           STRING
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

LEGACY_B_GRID = [[p, 'TRAIN', 1, 11] for p in range(1, 6)] + [
    [7, 'VALIDATION', 11, 11], [9, 'TEST', 11, 11],
]
ACCEPTANCE = {
    'phase': 'VALIDATION', 'primary_metric': 'MAE',
    'comparison': 'model_mae_strictly_below_persistence_mae',
    'population': 'identical eligible rows for model and baseline',
    'if_met': 'EXPERIMENTAL_ADOPTED',
    'if_missed': 'EXPERIMENTAL_BASELINE_PREFERRED',
}

# The procedure version that produced an artifact also fixes the shape of the
# configuration it hashed. m1-fit-2 predates fit-input provenance: reconciling its
# digest requires the original shape, and claiming otherwise would attribute to that
# run a control it never had.
LEGACY_CODE_VERSIONS = ('m1-fit-2',)


def artifact_config(body, dataset_version, variant, record, requested, phases):
    """Rebuild the configuration a historic artifact was hashed under.

    Returns the reconciled configuration and how its effective input is known.
    A digest can only be reconciled with the exact shape that produced it, so the
    legacy shape is reconstructed instead of being upgraded in place.
    """
    config = {
        'model_task': 'M1', 'protocol': body['protocol'], 'protocol_variant': variant,
        'dataset_version': dataset_version, 'dataset_hash': requested['dataset_hash'],
        'feature_columns': body['feature_columns'], 'primary_metric': 'MAE',
        'estimator': 'univariate_ols_with_persistence_baseline',
        'acceptance': ACCEPTANCE, 'windows': phases,
        'procedure_version': record['CODE_VERSION'],
    }
    recorded = body.get('config', {}).get('fit_input_hash')
    if record['CODE_VERSION'] in LEGACY_CODE_VERSIONS:
        if recorded:
            raise ValueError('A legacy artifact cannot carry fit-input provenance.')
        provenance = 'VERIFIED_AT_FREEZE_ONLY'
    else:
        if not recorded:
            raise ValueError('The fit did not record its effective input; do not open TEST.')
        config['fit_input_hash'] = recorded
        provenance = 'RECORDED_AT_FIT_TIME'
    digest = hashlib.sha256(json.dumps(config, sort_keys=True).encode('utf-8')).hexdigest()
    if digest != requested['config_hash']:
        raise ValueError('Selected artifact configuration cannot be reconciled with the approved grid.')
    return config, provenance



def run(session, dataset_version, freeze_request, frozen_by, notes):
    executor = session.sql('SELECT CURRENT_USER()').collect()[0][0]
    owner = session.sql(
        'SELECT EXECUTOR FROM EXAMEN_G9.DEV_I1.M1_RESERVATION_LOCK WHERE SLOT = 1',
    ).collect()
    if len(owner) != 1 or owner[0][0] != executor or frozen_by != executor:
        raise ValueError('Only the assigned executor may freeze an M1 artifact.')
    if not frozen_by or not frozen_by.strip():
        raise ValueError('A freeze needs a responsible identity.')

    try:
        requested = json.loads(freeze_request)
        keys = {'config_hash', 'run_id', 'model_version', 'dataset_hash', 'protocol_variant'}
        if (not isinstance(requested, dict) or set(requested) != keys
                or any(not isinstance(v, str) or not v.strip() for v in requested.values())):
            raise ValueError('Incomplete artifact identity.')
    except (TypeError, ValueError) as exc:
        raise ValueError('A freeze requires an explicit config, run, artifact, '
                         'dataset hash and protocol variant.') from exc
    config_hash = requested['config_hash']

    artifact = session.sql(
        """
        SELECT a.MODEL_VERSION, a.DATASET_HASH, a.CODE_VERSION, a.ARTIFACT,
               r.SLOPE, r.INTERCEPT, v.ACCEPTANCE
        FROM EXAMEN_G9.DEV_I1.M1_ARTIFACTS AS a
        JOIN EXAMEN_G9.DEV_I1.M1_RUNS AS r
          ON a.RUN_ID = r.RUN_ID AND a.CONFIG_HASH = r.CONFIG_HASH
        JOIN EXAMEN_G9.DEV_I1.M1_CALL_EVIDENCE AS e
          ON a.RUN_ID = e.RUN_ID AND e.STAGE = 'fit'
        JOIN EXAMEN_G9.DEV_I1.M1_METRICS AS v
          ON a.RUN_ID = v.RUN_ID AND v.PHASE = 'VALIDATION' AND v.SEGMENT IS NULL
        WHERE a.CONFIG_HASH = ? AND a.RUN_ID = ? AND a.MODEL_VERSION = ?
          AND a.DATASET_HASH = ? AND r.DATASET_VERSION = ? AND r.PROTOCOL_VARIANT = ?
          AND a.CODE_VERSION = r.PROCEDURE_VERSION AND v.N = r.N_VALIDATION
          AND r.PHASE_EVALUATED = 'VALIDATION' AND NOT r.HOLDOUT_READ
          AND NULLIF(TRIM(e.CALL_QUERY_ID), '') IS NOT NULL
        """,
        params=[config_hash, requested['run_id'], requested['model_version'],
                requested['dataset_hash'], dataset_version, requested['protocol_variant']],
    ).collect()
    if len(artifact) != 1:
        raise ValueError('Expected exactly one selected artifact with fit CALL evidence.')
    record = artifact[0].as_dict()
    body = json.loads(record['ARTIFACT']) if isinstance(record['ARTIFACT'], str) \
        else record['ARTIFACT']

    if body['dataset_version'] != dataset_version:
        raise ValueError('Artifact belongs to dataset ' + str(body['dataset_version'])
                         + ', not ' + str(dataset_version))

    variant = requested['protocol_variant']
    grid = [[int(p), phase, int(lo), int(hi)] for p, phase, lo, hi in session.sql(
        """
        SELECT PERIOD, PHASE, MONTH_FROM, MONTH_TO
        FROM EXAMEN_G9.DEV_I1.M1_PHASES WHERE PROTOCOL_VARIANT = ?
        ORDER BY PERIOD
        """,
        params=[variant],
    ).collect()]
    if variant != 'ORDINAL_B' or grid != LEGACY_B_GRID:
        raise ValueError('The ORDINAL_B cohort/month grid does not match the approved grid.')
    if (body['protocol'] != 'ORDINAL_EXPERIMENTAL' or body['protocol_variant'] != variant
            or body['use_status'] != 'EXPERIMENTAL' or body['holdout_evaluated']
            or body['feature_columns'] != ['SAVINGS_LAG0']
            or body['config_hash'] != config_hash or body['dataset_hash'] != requested['dataset_hash']
            or body['model_version'] != requested['model_version']
            or body['procedure_version'] != record['CODE_VERSION']
            or body['acceptance'] not in (ACCEPTANCE['if_met'], ACCEPTANCE['if_missed'])
            or body['acceptance'] != record['ACCEPTANCE']
            or float(body['slope']) != float(record['SLOPE'])
            or float(body['intercept']) != float(record['INTERCEPT'])
            or not all(math.isfinite(float(body[k])) for k in ('slope', 'intercept'))):
        raise ValueError('Selected artifact metadata is not consistent with the approved model.')

    phases = {phase: ','.join(str(p) for p, role, _, _ in grid if role == phase)
              for phase in ('TRAIN', 'VALIDATION', 'TEST')}
    config, provenance = artifact_config(
        body, dataset_version, variant, record, requested, phases)

    live = session.sql(
        """
        SELECT i.INPUT_HASH, t.INPUT_HASH FROM EXAMEN_G9.DEV_I1.M1_FIT_INPUT_IDENTITY i
        JOIN EXAMEN_G9.DEV_I1.M1_TEST_INPUT_IDENTITY t ON t.PROTOCOL_VARIANT = i.PROTOCOL_VARIANT
        JOIN EXAMEN_G9.DEV_I1.M1_MANIFEST m
          ON m.DATASET_VERSION = ? AND m.SHA256 = ?
        WHERE i.PROTOCOL_VARIANT = ? AND EXISTS (
          SELECT 1 FROM EXAMEN_G9.DEV_I1.M1_GATE_PASSES g
          WHERE g.DATASET_VERSION = m.DATASET_VERSION AND g.DATASET_HASH = m.SHA256
            AND g.PROTOCOL_VARIANT = i.PROTOCOL_VARIANT AND g.INPUT_HASH = i.INPUT_HASH
            AND g.TEST_INPUT_HASH = t.INPUT_HASH AND g.GATE_VERSION = 'm1-gate-2'
        )
        """,
        params=[dataset_version, requested['dataset_hash'], variant],
    ).collect()
    if len(live) != 1:
        raise ValueError('Freeze requires the current effective input to pass the quality gate.')
    # Only a fit that recorded its input can be compared with it. A legacy artifact
    # gets the current identity recorded, labelled as a later verification.
    if provenance == 'RECORDED_AT_FIT_TIME' and live[0][0] != config['fit_input_hash']:
        raise ValueError('The current effective input is not the one the artifact was fitted on.')
    snapshot = {
        'schema': 'm1-freeze-snapshot/v1', 'fit_run_id': requested['run_id'],
        'config_hash': config_hash, 'config': config, 'grid': grid,
        'fit_input_hash': live[0][0], 'fit_input_provenance': provenance,
        'artifact_version': record['MODEL_VERSION'],
        'test_input_hash': live[0][1],
        'slope': body['slope'], 'intercept': body['intercept'],
        'validation_decision': body['acceptance'], 'operator_note': notes,
    }
    canonical = json.dumps(snapshot, sort_keys=True, allow_nan=False)
    snapshot_notes = json.dumps({
        'snapshot': snapshot, 'sha256': hashlib.sha256(canonical.encode('utf-8')).hexdigest(),
    }, sort_keys=True)

    session.sql('BEGIN TRANSACTION').collect()
    try:
        store_freeze(session, dataset_version, config_hash, frozen_by, snapshot_notes, record, body)
        session.sql('COMMIT').collect()
    except Exception:
        session.sql('ROLLBACK').collect()
        raise

    return json.dumps({
        'frozen': True, 'config_hash': config_hash, 'dataset_version': dataset_version,
        'dataset_hash': record['DATASET_HASH'], 'artifact_version': record['MODEL_VERSION'],
        'run_id': requested['run_id'], 'code_version': record['CODE_VERSION'],
        'fit_input_provenance': provenance, 'frozen_by': frozen_by,
    }, sort_keys=True)


def store_freeze(session, dataset_version, config_hash, frozen_by, notes, record, body):
    locked = session.sql(
        'UPDATE EXAMEN_G9.DEV_I1.M1_RESERVATION_LOCK SET REVISION = REVISION + 1 '
        'WHERE SLOT = 1 AND EXECUTOR = CURRENT_USER()',
    ).collect()
    if len(locked) != 1 or int(locked[0][0]) != 1:
        raise ValueError('Expected exactly one reservation lock row.')

    existing = session.sql(
        'SELECT CONFIG_HASH FROM EXAMEN_G9.DEV_I1.M1_FREEZE WHERE DATASET_VERSION = ?',
        params=[dataset_version],
    ).collect()
    if existing:
        raise ValueError('Dataset ' + str(dataset_version) + ' is already frozen under '
                         + existing[0].as_dict()['CONFIG_HASH']
                         + '. A second freeze would imply a second selection.')
    if session.sql(
        """
        SELECT 1 FROM EXAMEN_G9.DEV_I1.M1_RUNS WHERE DATASET_VERSION = ?
          AND PROTOCOL_VARIANT = ? AND (HOLDOUT_READ OR PHASE_EVALUATED = 'TEST')
        LIMIT 1
        """,
        params=[dataset_version, body['protocol_variant']],
    ).collect():
        raise ValueError('TEST was already used for this dataset and protocol.')

    session.sql(
        """
        INSERT INTO EXAMEN_G9.DEV_I1.M1_FREEZE
          (CONFIG_HASH, DATASET_VERSION, DATASET_HASH, FEATURE_COLUMN, PROTOCOL,
           PROTOCOL_VARIANT, PRIMARY_METRIC, ARTIFACT_VERSION, CODE_VERSION,
           FROZEN_AT, FROZEN_BY, NOTES)
        VALUES (?, ?, ?, ?, ?, ?, 'MAE', ?, ?, SYSDATE(), ?, ?)
        """,
        params=[config_hash, dataset_version, record['DATASET_HASH'],
                body['feature_columns'][0], body['protocol'],
                body['protocol_variant'], record['MODEL_VERSION'],
                record['CODE_VERSION'], frozen_by.strip(), notes],
    ).collect()

$$;
