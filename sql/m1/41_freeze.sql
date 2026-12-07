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
  CONFIG_HASH     STRING,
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
import json


def run(session, dataset_version, config_hash, frozen_by, notes):
    if not frozen_by or not frozen_by.strip():
        raise ValueError('A freeze needs a responsible identity.')

    artifact = session.sql(
        """
        SELECT MODEL_VERSION, DATASET_HASH, CODE_VERSION, ARTIFACT
        FROM EXAMEN_G9.DEV_I1.M1_ARTIFACTS
        WHERE CONFIG_HASH = ?
        """,
        params=[config_hash],
    ).collect()
    if not artifact:
        raise ValueError('No artifact for config hash ' + str(config_hash)
                         + '; fit before freezing.')
    record = artifact[0].as_dict()
    body = json.loads(record['ARTIFACT']) if isinstance(record['ARTIFACT'], str) \
        else record['ARTIFACT']

    if body['dataset_version'] != dataset_version:
        raise ValueError('Artifact belongs to dataset ' + str(body['dataset_version'])
                         + ', not ' + str(dataset_version))

    existing = session.sql(
        'SELECT CONFIG_HASH FROM EXAMEN_G9.DEV_I1.M1_FREEZE WHERE DATASET_VERSION = ?',
        params=[dataset_version],
    ).collect()
    if existing:
        raise ValueError('Dataset ' + str(dataset_version) + ' is already frozen under '
                         + existing[0].as_dict()['CONFIG_HASH']
                         + '. A second freeze would imply a second selection.')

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

    return json.dumps({
        'frozen': True,
        'config_hash': config_hash,
        'dataset_version': dataset_version,
        'dataset_hash': record['DATASET_HASH'],
        'artifact_version': record['MODEL_VERSION'],
        'code_version': record['CODE_VERSION'],
        'frozen_by': frozen_by.strip(),
    }, sort_keys=True)
$$;
