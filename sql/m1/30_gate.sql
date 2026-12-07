-- M1 / executable quality gate. Raises and therefore stops the flow.
--
-- The review's point was exact: reading M1_QUALITY and then proceeding anyway is not a
-- gate. This procedure raises on the first violated invariant and returns the full
-- report only when every check passes.
--
-- It distinguishes candidates from eligible pairs. A missing label is a valid,
-- quantified exclusion; a duplicated key, a null feature or a count that disagrees with
-- the manifest is an integrity failure. Conflating the two would either hide corruption
-- or reject good data.

USE ROLE R_BI_ANALYST;
USE WAREHOUSE WH_PC4;
USE DATABASE EXAMEN_G9;
USE SCHEMA DEV_I1;

ALTER SESSION SET QUERY_TAG = 'FINSIGHT_I1_M1_GATE_DDL';

CREATE OR REPLACE PROCEDURE EXAMEN_G9.DEV_I1.M1_QUALITY_GATE(
  DATASET_VERSION  STRING,
  PROTOCOL_VARIANT STRING,
  STAGE_BYTES      NUMBER
)
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
AS
$$
import json

GATE_VERSION = 'm1-gate-2'


def one(session, sql, params=None):
    rows = session.sql(sql, params=params or []).collect()
    return rows[0].as_dict() if rows else {}


def run(session, dataset_version, protocol_variant, stage_bytes):
    report = {'gate_version': GATE_VERSION, 'dataset_version': dataset_version,
              'protocol_variant': protocol_variant, 'checks': []}
    failures = []

    manifest = one(
        session,
        "SELECT * FROM EXAMEN_G9.DEV_I1.M1_MANIFEST WHERE DATASET_VERSION = ?",
        [dataset_version],
    )
    if not manifest:
        raise ValueError('No manifest registered for dataset_version ' + str(dataset_version))
    manifest_json = manifest['MANIFEST']
    if isinstance(manifest_json, str):
        manifest_json = json.loads(manifest_json)
    identity_sql = (
        'SELECT INPUT_HASH FROM EXAMEN_G9.DEV_I1.M1_FIT_INPUT_IDENTITY '
        'WHERE PROTOCOL_VARIANT = ?'
    )
    initial_identity = one(session, identity_sql, [protocol_variant]).get('INPUT_HASH')
    test_identity_sql = identity_sql.replace('M1_FIT_INPUT_IDENTITY', 'M1_TEST_INPUT_IDENTITY')
    initial_test_identity = one(session, test_identity_sql, [protocol_variant]).get('INPUT_HASH')

    def check(name, observed, expected, ok=None, note=None):
        passed = (observed == expected) if ok is None else bool(ok)
        report['checks'].append({'check': name, 'observed': observed,
                                 'expected': expected, 'passed': passed,
                                 'note': note})
        if not passed:
            failures.append(name)

    # 1. Identity of the loaded file. Byte size is NOT identity: PUT re-packaged the gzip
    #    (size and MD5 changed, content did not). The content fingerprint below is the
    #    real proof; the size delta is recorded for the audit trail.
    staged_delta = None if stage_bytes is None else int(stage_bytes) - int(manifest['GZ_BYTES'])
    report['stage_bytes_delta'] = staged_delta
    check('stage_size_plausible', staged_delta, None,
          ok=staged_delta is None or abs(staged_delta) <= max(4096, manifest['GZ_BYTES'] // 100),
          note='byte identity is not claimed; upload may re-package the gzip')

    # 2. Loaded rows and grain.
    staging = one(
        session,
        """
        SELECT COUNT(*) AS ROWS_LOADED,
               COUNT(DISTINCT ID || '|' || PERIOD || '|' || MONTH) AS DISTINCT_KEYS,
               COUNT(DISTINCT ID) AS ENTITIES,
               SUM(CASE WHEN SAVINGS_INDEX IS NULL THEN 1 ELSE 0 END) AS NULL_FEATURES,
               SUM(CASE WHEN SAVINGS_INDEX::STRING IN ('NaN','Infinity','-Infinity')
                        THEN 1 ELSE 0 END) AS NON_FINITE,
               SUM(CASE WHEN SAVINGS_INDEX < 0 THEN 1 ELSE 0 END) AS NEGATIVE,
               SUM(CASE WHEN MONTH NOT BETWEEN 1 AND 12 THEN 1 ELSE 0 END) AS BAD_MONTH,
               SUM(CASE WHEN PERIOD NOT IN (
                     'period_1','period_2','period_3','period_4','period_5',
                     'period_6','period_7','period_8','period_9')
                   THEN 1 ELSE 0 END) AS BAD_PERIOD
        FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS
        """,
    )
    check('rows_loaded', int(staging['ROWS_LOADED'] or 0), int(manifest['EXPECTED_ROWS']))
    check('grain_exact', int(staging['DISTINCT_KEYS'] or 0), int(staging['ROWS_LOADED'] or 0),
          note='rows must equal distinct (id, period, month) keys')
    check('entities', int(staging['ENTITIES'] or 0), int(manifest['EXPECTED_ENTITIES']))
    check('null_features', int(staging['NULL_FEATURES'] or 0), 0)
    check('non_finite_values', int(staging['NON_FINITE'] or 0), 0)
    check('negative_values', int(staging['NEGATIVE'] or 0), 0)
    check('bad_month', int(staging['BAD_MONTH'] or 0), 0)
    check('bad_period', int(staging['BAD_PERIOD'] or 0), 0)

    # 3. Content fingerprint. This is what actually proves the loaded rows are the
    #    extracted rows: exact aggregates and per-period counts, not byte length.
    fingerprint = one(
        session,
        """
        SELECT ROUND(SUM(SAVINGS_INDEX), 4) AS SUM_SAVINGS,
               SUM(CASE WHEN SAVINGS_INDEX = 0 THEN 1 ELSE 0 END) AS ZEROS,
               SUM(CASE WHEN SAVINGS_INDEX < 0 THEN 1 ELSE 0 END) AS NEGATIVES,
               SUM(CASE WHEN MONTH = 12 THEN 1 ELSE 0 END) AS MONTH12
        FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS
        """,
    )
    check('sum_savings',
          round(float(fingerprint['SUM_SAVINGS'] or 0), 4),
          round(float(manifest_json['sum_savings']), 4))
    check('zero_savings', int(fingerprint['ZEROS'] or 0),
          int(manifest_json['zero_savings']))
    check('negative_savings', int(fingerprint['NEGATIVES'] or 0),
          int(manifest_json['negative_savings']))
    check('month12_rows', int(fingerprint['MONTH12'] or 0),
          int(manifest_json['month12_rows']))

    expected_periods = manifest_json['per_period_rows']
    for row in session.sql(
        """
        SELECT PERIOD, COUNT(*) AS N FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS
        GROUP BY PERIOD ORDER BY PERIOD
        """,
    ).collect():
        record = row.as_dict()
        check('rows_' + record['PERIOD'], int(record['N'] or 0),
              int(expected_periods[record['PERIOD']]))

    # 4. One entity belongs to exactly one cohort.
    multi = one(
        session,
        """
        SELECT COUNT(*) AS N FROM (
          SELECT ID FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS
          GROUP BY ID HAVING COUNT(DISTINCT PERIOD) > 1
        )
        """,
    )
    check('id_in_multiple_periods', int(multi['N'] or 0), 0)

    # 5. Union cardinality: features and labels partition the staging keys by month.
    derived = one(
        session,
        """
        SELECT (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I1.M1_FEATURES) AS FEATURE_ROWS,
               (SELECT COUNT(*) FROM EXAMEN_G9.DEV_I1.M1_LABELS)   AS LABEL_ROWS,
               (SELECT COUNT(*) FROM (
                  SELECT DISTINCT ID FROM EXAMEN_G9.DEV_I1.M1_FEATURES
                  UNION
                  SELECT DISTINCT ID FROM EXAMEN_G9.DEV_I1.M1_LABELS
                )) AS UNION_ENTITIES
        """,
    )
    check('union_entities', int(derived['UNION_ENTITIES'] or 0), int(staging['ENTITIES'] or 0),
          note='every staging entity must appear in features, labels, or both')
    expected_feature_rows = (
        int(manifest['EXPECTED_ROWS'])
        - one(session,
              """SELECT COUNT(*) AS N FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS
                 WHERE MONTH = 12""")['N']
    )
    check('feature_rows', int(derived['FEATURE_ROWS'] or 0), int(expected_feature_rows),
          note='staging rows minus the month-12 origin months')

    # 6. Eligible pairs per phase against the manifest for the chosen variant.
    quality = session.sql(
        """
        SELECT PHASE, ELIGIBLE_PAIRS, DUPLICATE_KEYS, NULL_FEATURES, NULL_LABELS,
               NON_FINITE_FEATURES, NON_FINITE_LABELS, ENTITIES
        FROM EXAMEN_G9.DEV_I1.M1_QUALITY
        WHERE PROTOCOL_VARIANT = ?
        """,
        params=[protocol_variant],
    ).collect()
    check('phase_set', sorted(row.as_dict()['PHASE'] for row in quality),
          ['TEST', 'TRAIN', 'VALIDATION'])
    expected = (manifest_json['protocol_a'] if protocol_variant == 'ORDINAL_A'
                else manifest_json['protocol_b'])
    report['quality'] = [row.as_dict() for row in quality]
    for row in quality:
        record = row.as_dict()
        phase = record['PHASE'].lower()
        check('eligible_pairs_' + phase, int(record['ELIGIBLE_PAIRS'] or 0),
              int(expected[phase + '_pairs']))
        check('duplicate_keys_' + phase, int(record['DUPLICATE_KEYS'] or 0), 0)
        check('null_labels_' + phase, int(record['NULL_LABELS'] or 0), 0,
              note='an eligible pair must have an observed label')
        check('non_finite_features_' + phase, int(record['NON_FINITE_FEATURES'] or 0), 0)
        check('non_finite_labels_' + phase, int(record['NON_FINITE_LABELS'] or 0), 0)

    final_identity = one(session, identity_sql, [protocol_variant]).get('INPUT_HASH')
    check('fit_input_unchanged', final_identity, initial_identity,
          ok=bool(initial_identity) and final_identity == initial_identity)
    final_test_identity = one(session, test_identity_sql, [protocol_variant]).get('INPUT_HASH')
    check('test_input_unchanged', final_test_identity, initial_test_identity,
          ok=bool(initial_test_identity) and final_test_identity == initial_test_identity)
    report['failures'] = failures
    if failures:
        raise ValueError('QUALITY GATE FAILED: ' + ', '.join(failures)
                         + ' | report=' + json.dumps(report, default=str))
    session.sql(
        """
        INSERT INTO EXAMEN_G9.DEV_I1.M1_GATE_PASSES
          (DATASET_VERSION, DATASET_HASH, PROTOCOL_VARIANT, INPUT_HASH, TEST_INPUT_HASH, GATE_VERSION)
        VALUES (?, ?, ?, ?, ?, ?)
        """,
        params=[dataset_version, manifest['SHA256'], protocol_variant,
                initial_identity, initial_test_identity, GATE_VERSION],
    ).collect()
    report['input_hash'] = initial_identity
    return json.dumps(report, default=str)
$$;
