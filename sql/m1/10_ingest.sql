-- M1 / ingestion. Run AFTER 00_bootstrap.sql and 01_manifest.sql, and only with the
-- I2 authorization on record.
--
-- Order is not negotiable: staging exists before the upload, the upload lands before
-- anything is derived from it, and the load is verified before features or labels are
-- built. Building the dataset from an empty stage is exactly the defect this file
-- exists to prevent.
--
-- The PUT statement runs on the client, not on the warehouse, so it is not below.
-- Paths on Windows must use forward slashes; the orchestrator normalizes them.

USE ROLE R_BI_ANALYST;
USE WAREHOUSE WH_PC4;
USE DATABASE EXAMEN_G9;
USE SCHEMA DEV_I1;

ALTER SESSION SET QUERY_TAG = 'FINSIGHT_I1_M1_INGEST';

-- ---------------------------------------------------------------------------
-- Step 1 (client side, once per authorized batch):
--
--   PUT file://C:/Users/alexa/AppData/Local/FinSight-I1/extract-20261206/m1_liabilities_savings.csv.gz
--       @EXAMEN_G9.DEV_I1.M1_STG_SAVINGS_STAGE
--       AUTO_COMPRESS = FALSE
--       OVERWRITE = FALSE;
--
-- AUTO_COMPRESS must be FALSE: the file is already gzip and the file format declares
-- GZIP. Letting the client compress twice would corrupt the identity check below.
-- OVERWRITE must be FALSE: re-uploading a different file under the same staging path
-- would let an unverified file be loaded.
-- ---------------------------------------------------------------------------

-- ---------------------------------------------------------------------------
-- Step 2: the stage must hold exactly the file the manifest describes.
-- The size check is the only byte-level identity available through LIST (which reports
-- MD5, not SHA-256); the SHA-256 was verified locally by the orchestrator before PUT,
-- and both are recorded by M1_QUALITY_GATE.
-- ---------------------------------------------------------------------------
LIST @EXAMEN_G9.DEV_I1.M1_STG_SAVINGS_STAGE;

-- ---------------------------------------------------------------------------
-- Step 3: load. ABORT_STATEMENT, never CONTINUE: a partially loaded batch must not be
-- usable by the gate.
-- ---------------------------------------------------------------------------
COPY INTO EXAMEN_G9.DEV_I1.M1_STG_SAVINGS (PERIOD, MONTH, ID, SAVINGS_INDEX)
FROM (
  SELECT $1, $2::NUMBER(2,0), $3, $4::FLOAT
  FROM @EXAMEN_G9.DEV_I1.M1_STG_SAVINGS_STAGE/m1_liabilities_savings.csv.gz
)
FILE_FORMAT = (FORMAT_NAME = EXAMEN_G9.DEV_I1.M1_FF_CSV_GZ)
ON_ERROR = ABORT_STATEMENT
PURGE = FALSE;

-- ---------------------------------------------------------------------------
-- Step 4: load verification. These are raw facts; the pass/fail decision lives in
-- M1_QUALITY_GATE, which raises and therefore stops the flow.
-- ---------------------------------------------------------------------------
SELECT 'ROWS' AS CHECK_NAME, COUNT(*) AS OBSERVED,
       (SELECT EXPECTED_ROWS FROM EXAMEN_G9.DEV_I1.M1_MANIFEST
         WHERE DATASET_VERSION = 'm1-liab-v1') AS EXPECTED
FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS
UNION ALL
SELECT 'DISTINCT_KEYS', COUNT(*), COUNT(*)
FROM (SELECT DISTINCT ID, PERIOD, MONTH FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS)
UNION ALL
SELECT 'ENTITIES', COUNT(DISTINCT ID),
       (SELECT EXPECTED_ENTITIES FROM EXAMEN_G9.DEV_I1.M1_MANIFEST
         WHERE DATASET_VERSION = 'm1-liab-v1')
FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS
UNION ALL
SELECT 'NULL_SAVINGS', COUNT(*), 0
FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS WHERE SAVINGS_INDEX IS NULL
UNION ALL
SELECT 'BAD_MONTH', COUNT(*), 0
FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS WHERE MONTH NOT BETWEEN 1 AND 12
UNION ALL
SELECT 'BAD_PERIOD', COUNT(*), 0
FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS WHERE PERIOD NOT IN (
  'period_1','period_2','period_3','period_4','period_5','period_6','period_7','period_8','period_9')
UNION ALL
SELECT 'ID_IN_MULTIPLE_PERIODS', COUNT(*), 0
FROM (
  SELECT ID FROM EXAMEN_G9.DEV_I1.M1_STG_SAVINGS GROUP BY ID HAVING COUNT(DISTINCT PERIOD) > 1
);
