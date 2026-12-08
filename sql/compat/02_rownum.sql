CREATE TEMP TABLE compat_rownum (val integer);
INSERT INTO compat_rownum VALUES (30), (10), (50), (20), (40);
SELECT val FROM compat_rownum WHERE ROWNUM <= 3 ORDER BY val DESC;
