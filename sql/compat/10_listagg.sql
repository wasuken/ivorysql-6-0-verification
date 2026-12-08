CREATE TEMP TABLE compat_names (name VARCHAR2(20));
INSERT INTO compat_names VALUES ('Charlie'), ('Alice'), ('Bob');
SELECT LISTAGG(name, ',') WITHIN GROUP (ORDER BY name) FROM compat_names;
