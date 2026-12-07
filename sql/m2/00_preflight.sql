-- I1 only. Read-only. This file records the privilege scope that is already in force;
-- it never grants anything. Nothing in `sql/m2/` issues GRANT, CREATE ROLE or any other
-- privilege change, so a release cannot widen its own access.
--
-- Metadata commands only: they use no warehouse and add no compute cost.
--
-- Why this exists: `10_savings_interface.sql` needs CREATE VIEW on DEV_I1 and SELECT on
-- M1_MANIFEST and M1_STG_SAVINGS. If any of them were missing, the deploy itself would
-- fail loudly, which is the authoritative check. This file is the evidence collected
-- before that attempt, so we do not ask I2 for a privilege the role already holds.

USE ROLE R_BI_ANALYST;
USE DATABASE EXAMEN_G9;
USE SCHEMA DEV_I1;

SELECT CURRENT_USER() AS IDENTITY, CURRENT_ROLE() AS SESSION_ROLE;

-- Expect at least one CREATE VIEW row and one USAGE row whose GRANTEE_NAME is this role
-- or a role it inherits.
SHOW GRANTS ON SCHEMA EXAMEN_G9.DEV_I1;
SELECT * FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
WHERE "privilege" IN ('CREATE VIEW', 'USAGE')
ORDER BY "privilege", "grantee_name";

-- The same scope when it comes through the role hierarchy instead of the schema.
SHOW GRANTS TO ROLE R_BI_ANALYST;
SELECT * FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
WHERE "privilege" IN ('CREATE VIEW', 'SELECT', 'USAGE')
ORDER BY "privilege";
