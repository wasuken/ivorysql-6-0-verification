\set ON_ERROR_STOP on
\set VERBOSITY verbose
CREATE EXTENSION IF NOT EXISTS dblink;
SELECT extname, extversion FROM pg_extension WHERE extname = 'dblink';
CREATE SCHEMA ivorysql_check_failure03;
CREATE TABLE ivorysql_check_failure03.marker (id integer);

\echo === Anonymous control without PRAGMA or COMMIT ===
DECLARE
    n integer;
BEGIN
    NULL;
END;
/

\echo === Minimal anonymous with PRAGMA only ===
\set ON_ERROR_STOP off
DECLARE
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    NULL;
END;
/
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === Named procedure per IvorySQL documentation, without explicit COMMIT ===
\set ON_ERROR_STOP on
CREATE PROCEDURE ivorysql_check_failure03.insert_autonomous() AS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO ivorysql_check_failure03.marker VALUES (2);
END;
/
BEGIN;
INSERT INTO ivorysql_check_failure03.marker VALUES (1);
\set ON_ERROR_STOP off
CALL ivorysql_check_failure03.insert_autonomous();
\echo error=:ERROR sqlstate=:SQLSTATE
\set ON_ERROR_STOP on
ROLLBACK;
SELECT id FROM ivorysql_check_failure03.marker ORDER BY id;
TRUNCATE ivorysql_check_failure03.marker;

\echo === Named procedure with explicit COMMIT ===
CREATE PROCEDURE ivorysql_check_failure03.insert_and_commit() AS
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO ivorysql_check_failure03.marker VALUES (2);
    COMMIT;
END;
/
BEGIN;
INSERT INTO ivorysql_check_failure03.marker VALUES (1);
\set ON_ERROR_STOP off
CALL ivorysql_check_failure03.insert_and_commit();
\echo error=:ERROR sqlstate=:SQLSTATE
\set ON_ERROR_STOP on
ROLLBACK;
SELECT id FROM ivorysql_check_failure03.marker ORDER BY id;

\echo === Original SQL shape in independent session fixture ===
BEGIN;
INSERT INTO ivorysql_check_failure03.marker VALUES (1);
\set ON_ERROR_STOP off
DECLARE
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO ivorysql_check_failure03.marker VALUES (2);
    COMMIT;
END;
/
\echo error=:ERROR sqlstate=:SQLSTATE
\set ON_ERROR_STOP on
ROLLBACK;
SELECT id FROM ivorysql_check_failure03.marker ORDER BY id;

DROP PROCEDURE ivorysql_check_failure03.insert_and_commit();
DROP PROCEDURE ivorysql_check_failure03.insert_autonomous();
DROP TABLE ivorysql_check_failure03.marker;
DROP SCHEMA ivorysql_check_failure03;
