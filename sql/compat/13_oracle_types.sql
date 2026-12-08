CREATE TEMP TABLE compat_types (name VARCHAR2(20), amount NUMBER(10,2), recorded_at DATE);
INSERT INTO compat_types VALUES ('Alice', 1234.56, TO_DATE('2026-12-08 13:14:15', 'YYYY-MM-DD HH24:MI:SS'));
SELECT name, amount, TO_CHAR(recorded_at, 'YYYY-MM-DD HH24:MI:SS') FROM compat_types;
