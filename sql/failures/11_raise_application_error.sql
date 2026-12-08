\set ON_ERROR_STOP on
\set VERBOSITY verbose
\echo === Procedure catalog ===
SELECT pronamespace::regnamespace AS schema, proname
FROM pg_proc
WHERE proname ILIKE '%raise_application%';

\echo === Search path and relevant schemas ===
SHOW search_path;
SELECT current_schemas(true);
SELECT nspname FROM pg_namespace
WHERE lower(nspname) IN ('sys', 'dbms_standard', 'dbms_output', 'dbms_lock', 'dbms_scheduler')
ORDER BY nspname;
SELECT e.extname, n.nspname, e.extversion
FROM pg_extension e JOIN pg_namespace n ON n.oid = e.extnamespace
WHERE e.extname = 'ivorysql_ora';

\set ON_ERROR_STOP off
\echo === Minimal unqualified call ===
BEGIN
    RAISE_APPLICATION_ERROR(-20001, 'x');
END;
/
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === DBMS_STANDARD-qualified call ===
BEGIN
    DBMS_STANDARD.RAISE_APPLICATION_ERROR(-20001, 'x');
END;
/
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === Fully qualified SYS.DBMS_STANDARD ===
BEGIN
    SYS.DBMS_STANDARD.RAISE_APPLICATION_ERROR(-20001, 'x');
END;
/
\echo error=:ERROR sqlstate=:SQLSTATE

\set ON_ERROR_STOP on
\echo === Named user-defined exception and handler, without application error ===
DECLARE
    user_error EXCEPTION;
BEGIN
    RAISE user_error;
EXCEPTION
    WHEN user_error THEN
        DBMS_OUTPUT.PUT_LINE('caught user_error');
END;
/

\echo === DBMS_OUTPUT control ===
BEGIN
    DBMS_OUTPUT.PUT_LINE('hello');
END;
/
