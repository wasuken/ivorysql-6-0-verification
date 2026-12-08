\set ON_ERROR_STOP on
\set VERBOSITY verbose
WITH wanted(package_name) AS (
    VALUES ('dbms_standard'), ('dbms_output'), ('dbms_lock'), ('dbms_scheduler')
)
SELECT w.package_name, n.nspname AS package_schema,
       p.oid IS NOT NULL AS specification_exists,
       b.oid IS NOT NULL AS body_exists
FROM wanted w
LEFT JOIN pg_catalog.pg_package p ON lower(p.pkgname) = w.package_name
LEFT JOIN pg_catalog.pg_namespace n ON n.oid = p.pkgnamespace
LEFT JOIN pg_catalog.pg_package_body b ON b.pkgoid = p.oid
ORDER BY w.package_name;

SELECT pronamespace::regnamespace AS schema, proname
FROM pg_catalog.pg_proc
WHERE proname ILIKE '%raise_application%'
   OR proname ILIKE 'ora_dbms_output_put_line%'
ORDER BY 1, 2;

\echo === Package-resolved DBMS_OUTPUT call, qualified with SYS ===
BEGIN
    SYS.DBMS_OUTPUT.PUT_LINE('hello');
END;
/
