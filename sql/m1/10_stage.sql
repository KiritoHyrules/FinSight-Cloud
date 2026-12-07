-- M1 / D1: staging of the projected savings extraction.
-- Execution is authorized only after I2 confirms persistent ingestion scope in
-- EXAMEN_G9.DEV_I1 and I1 has the load and compute authorization on record.
-- Creates objects inside DEV_I1 only; never touches PC3 or PC4.

USE ROLE R_BI_ANALYST;
USE WAREHOUSE WH_PC4;
USE DATABASE EXAMEN_G9;
USE SCHEMA DEV_I1;

ALTER SESSION SET QUERY_TAG = 'FINSIGHT_I1_M1_DDL_STAGE';

CREATE OR REPLACE FILE FORMAT M1_FF_CSV_GZ
  TYPE = CSV
  COMPRESSION = GZIP
  SKIP_HEADER = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  EMPTY_FIELD_AS_NULL = TRUE
  NULL_IF = ('')
  TRIM_SPACE = TRUE
  ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE;

CREATE OR REPLACE STAGE M1_STG_SAVINGS_STAGE
  FILE_FORMAT = M1_FF_CSV_GZ
  COMMENT = 'Landing stage for m1_liabilities_savings.csv.gz (78.8 MB, sha256 81070218...)';

CREATE OR REPLACE TABLE M1_STG_SAVINGS (
  PERIOD        TEXT        NOT NULL,
  MONTH         NUMBER(2,0) NOT NULL,
  ID            TEXT        NOT NULL,
  SAVINGS_INDEX FLOAT,
  LOAD_BATCH    TIMESTAMP_NTZ DEFAULT SYSDATE(),
  CONSTRAINT M1_STG_SAVINGS_PK PRIMARY KEY (ID, PERIOD, MONTH)
);

-- Load step (run once per authorized batch, from the workstation that holds the file):
--   PUT file://<abs path>/m1_liabilities_savings.csv.gz @M1_STG_SAVINGS_STAGE AUTO_COMPRESS=FALSE;
--   COPY INTO M1_STG_SAVINGS (PERIOD, MONTH, ID, SAVINGS_INDEX)
--     FROM (SELECT $1, $2::NUMBER(2,0), $3, $4::FLOAT FROM @M1_STG_SAVINGS_STAGE/m1_liabilities_savings.csv.gz)
--     FILE_FORMAT = (FORMAT_NAME = M1_FF_CSV_GZ)
--     ON_ERROR = ABORT_STATEMENT
--     PURGE = FALSE;
