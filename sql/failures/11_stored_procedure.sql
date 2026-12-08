\set ON_ERROR_STOP on
\set VERBOSITY verbose
CREATE SCHEMA ivorysql_check_failure11;

CREATE PROCEDURE ivorysql_check_failure11.raise_unqualified() AS
    user_error EXCEPTION;
    PRAGMA EXCEPTION_INIT(user_error, -20001);
BEGIN
    RAISE_APPLICATION_ERROR(-20001, 'x');
END;
/

CREATE PROCEDURE ivorysql_check_failure11.raise_qualified() AS
    user_error EXCEPTION;
    PRAGMA EXCEPTION_INIT(user_error, -20001);
BEGIN
    DBMS_STANDARD.RAISE_APPLICATION_ERROR(-20001, 'x');
END;
/

\set ON_ERROR_STOP off
\echo === Oracle-documented stored-subprogram context, unqualified ===
CALL ivorysql_check_failure11.raise_unqualified();
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === Oracle-documented stored-subprogram context, DBMS_STANDARD-qualified ===
CALL ivorysql_check_failure11.raise_qualified();
\echo error=:ERROR sqlstate=:SQLSTATE

\set ON_ERROR_STOP on
DROP PROCEDURE ivorysql_check_failure11.raise_qualified();
DROP PROCEDURE ivorysql_check_failure11.raise_unqualified();
DROP SCHEMA ivorysql_check_failure11;
