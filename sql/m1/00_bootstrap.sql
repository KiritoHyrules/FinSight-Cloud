-- M1 / bootstrap. Idempotent, and deliberately not destructive.
--
-- This file creates infrastructure. It never truncates, drops or replaces a table that
-- holds evidence: M1_FREEZE, M1_RUNS, M1_METRICS, M1_ARTIFACTS and M1_HOLDOUT_EVALS
-- must survive re-runs. A second execution of the pipeline must add rows, not erase
-- them, or the freeze stops being a freeze.
--
-- Nothing here may leave EXAMEN_G9.DEV_I1. PC3 and PC4 are read-only to this role and
-- are not referenced at all.
--
-- Run only after I2 authorizes persistent ingestion and bounded compute in DEV_I1
-- (tracked in issue #4). Until then this file is a plan, not an executed artifact.

USE ROLE R_BI_ANALYST;
USE WAREHOUSE WH_PC4;
USE DATABASE EXAMEN_G9;
USE SCHEMA DEV_I1;

ALTER SESSION SET QUERY_TAG = 'FINSIGHT_I1_M1_BOOTSTRAP';

-- ---------------------------------------------------------------------------
-- Landing
-- ---------------------------------------------------------------------------
CREATE FILE FORMAT IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_FF_CSV_GZ
  TYPE = CSV
  COMPRESSION = GZIP
  SKIP_HEADER = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  EMPTY_FIELD_AS_NULL = TRUE
  NULL_IF = ('')
  TRIM_SPACE = TRUE
  ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE;

CREATE STAGE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_STG_SAVINGS_STAGE
  FILE_FORMAT = EXAMEN_G9.DEV_I1.M1_FF_CSV_GZ
  COMMENT = 'Landing for m1_liabilities_savings.csv.gz (78.8 MB, sha256 81070218...)';

-- Staging keeps the primary key as documentation only. The quality gate counts
-- duplicates itself instead of trusting the constraint, because a constraint that was
-- never violated is not evidence that the load was clean.
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_STG_SAVINGS (
  PERIOD        TEXT        NOT NULL,
  MONTH         NUMBER(2,0) NOT NULL,
  ID            TEXT        NOT NULL,
  SAVINGS_INDEX FLOAT,
  LOAD_BATCH    TIMESTAMP_NTZ DEFAULT SYSDATE(),
  CONSTRAINT M1_STG_SAVINGS_PK PRIMARY KEY (ID, PERIOD, MONTH)
);

-- ---------------------------------------------------------------------------
-- Manifest: the local counts and hashes become a database fact, so the gate can
-- reconcile the cloud load against what was actually extracted.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_MANIFEST (
  DATASET_VERSION   TEXT NOT NULL PRIMARY KEY,
  SHA256            TEXT NOT NULL,
  SOURCE_BYTES      NUMBER NOT NULL,
  GZ_BYTES          NUMBER NOT NULL,
  EXPECTED_ROWS     NUMBER NOT NULL,
  EXPECTED_ENTITIES NUMBER NOT NULL,
  MANIFEST          VARIANT NOT NULL,
  REGISTERED_AT     TIMESTAMP_NTZ NOT NULL DEFAULT SYSDATE()
);

-- ---------------------------------------------------------------------------
-- Phase grid. Protocol identity is data, not code, so the evaluation can be audited
-- without reading the orchestrator.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_PHASES (
  PROTOCOL_VARIANT TEXT        NOT NULL,
  PERIOD           NUMBER(1,0) NOT NULL,
  PHASE            TEXT        NOT NULL,
  MONTH_FROM       NUMBER(2,0) NOT NULL,
  MONTH_TO         NUMBER(2,0) NOT NULL,
  CONSTRAINT M1_PHASES_PK PRIMARY KEY (PROTOCOL_VARIANT, PERIOD)
);

-- ---------------------------------------------------------------------------
-- Derived model tables. Declared here so the build step can TRUNCATE + INSERT
-- inside a procedure instead of CREATE OR REPLACE, which would silently drop a
-- frozen dataset out from under a stored artifact.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_FEATURES (
  ID               TEXT NOT NULL,
  PERIOD           TEXT NOT NULL,
  PREDICTION_MONTH NUMBER(2,0) NOT NULL,
  SAVINGS_LAG0     FLOAT,
  SEGMENT          TEXT
);

CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_LABELS (
  ID             TEXT NOT NULL,
  PERIOD         TEXT NOT NULL,
  TARGET_MONTH   NUMBER(2,0) NOT NULL,
  TARGET_SAVINGS FLOAT
);

-- ---------------------------------------------------------------------------
-- Evidence tables. Created once. No CREATE OR REPLACE anywhere below.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_GATE_PASSES (
  DATASET_VERSION  TEXT NOT NULL,
  DATASET_HASH     TEXT NOT NULL,
  PROTOCOL_VARIANT TEXT NOT NULL,
  INPUT_HASH       TEXT NOT NULL,
  TEST_INPUT_HASH  TEXT NOT NULL,
  GATE_VERSION     TEXT NOT NULL,
  CHECKED_AT       TIMESTAMP_NTZ NOT NULL DEFAULT SYSDATE()
);

-- Mutable lock only; evidence is never updated. Every claimant updates this
-- same row inside an explicit transaction before checking or writing a claim.
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_RESERVATION_LOCK AS
SELECT 1::NUMBER AS SLOT, 0::NUMBER AS REVISION, CURRENT_USER() AS EXECUTOR;

CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_RUNS (
  RUN_ID            TEXT NOT NULL PRIMARY KEY,
  EXECUTED_AT       TIMESTAMP_NTZ NOT NULL,
  DATASET_VERSION   TEXT NOT NULL,
  CONFIG_HASH       TEXT NOT NULL,
  PROCEDURE_VERSION TEXT NOT NULL,
  PROTOCOL          TEXT NOT NULL,
  PROTOCOL_VARIANT  TEXT NOT NULL,
  USE_STATUS        TEXT NOT NULL,
  PHASE_EVALUATED   TEXT NOT NULL,
  HOLDOUT_READ      BOOLEAN NOT NULL,
  N_TRAIN           NUMBER,
  N_VALIDATION      NUMBER,
  N_TEST            NUMBER,
  SLOPE             FLOAT,
  INTERCEPT         FLOAT,
  SESSION_ID        TEXT,
  QUERY_TAG         TEXT,
  LAST_QUERY_ID     TEXT
);

CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_METRICS (
  RUN_ID          TEXT NOT NULL,
  PHASE           TEXT NOT NULL,
  SEGMENT         TEXT,
  N               NUMBER,
  MODEL_MAE       FLOAT,
  PERSISTENCE_MAE FLOAT,
  ACCEPTANCE      TEXT
);

CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_ARTIFACTS (
  RUN_ID        TEXT NOT NULL,
  MODEL_VERSION TEXT NOT NULL,
  CONFIG_HASH   TEXT NOT NULL,
  DATASET_HASH  TEXT NOT NULL,
  CODE_VERSION  TEXT NOT NULL,
  ARTIFACT      VARIANT NOT NULL,
  CREATED_AT    TIMESTAMP_NTZ NOT NULL DEFAULT SYSDATE()
);

CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_FREEZE (
  CONFIG_HASH       TEXT NOT NULL PRIMARY KEY,
  DATASET_VERSION   TEXT NOT NULL,
  DATASET_HASH      TEXT NOT NULL,
  FEATURE_COLUMN    TEXT NOT NULL,
  PROTOCOL          TEXT NOT NULL,
  PROTOCOL_VARIANT  TEXT NOT NULL,
  PRIMARY_METRIC    TEXT NOT NULL,
  ARTIFACT_VERSION  TEXT NOT NULL,
  CODE_VERSION      TEXT NOT NULL,
  FROZEN_AT         TIMESTAMP_NTZ NOT NULL,
  FROZEN_BY         TEXT NOT NULL,
  NOTES             TEXT
);

-- One selection pass per frozen configuration; audit reproductions are separate rows
-- and cannot masquerade as the selection.
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_HOLDOUT_EVALS (
  CONFIG_HASH TEXT NOT NULL,
  PURPOSE     TEXT NOT NULL,
  AUDIT_ID    TEXT NOT NULL DEFAULT 'SELECTION',
  RUN_ID      TEXT NOT NULL,
  EXECUTED_AT TIMESTAMP_NTZ NOT NULL DEFAULT SYSDATE(),
  CONSTRAINT M1_HOLDOUT_EVALS_PK PRIMARY KEY (CONFIG_HASH, PURPOSE, AUDIT_ID)
);
-- The real query id of each CALL, captured by the caller. A stored procedure cannot
-- tag its own session or observe the id of its own CALL, so the caller records it.
-- Append-only: this table exists to be auditable, never to be edited.
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_CALL_EVIDENCE (
  RUN_ID        TEXT NOT NULL,
  STAGE         TEXT NOT NULL,
  QUERY_TAG     TEXT,
  CALL_QUERY_ID TEXT NOT NULL,
  SESSION_ID    TEXT,
  CAPTURED_AT   TIMESTAMP_NTZ NOT NULL DEFAULT SYSDATE(),
  CONSTRAINT M1_CALL_EVIDENCE_PK PRIMARY KEY (RUN_ID, STAGE)
);
CREATE TABLE IF NOT EXISTS EXAMEN_G9.DEV_I1.M1_HOLDOUT_REPORTS (
  RUN_ID       TEXT NOT NULL,
  REPORT       VARIANT NOT NULL,
  RECORDED_AT  TIMESTAMP_NTZ NOT NULL DEFAULT SYSDATE()
);
