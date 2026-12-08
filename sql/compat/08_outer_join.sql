CREATE TEMP TABLE compat_a (id integer);
CREATE TEMP TABLE compat_b (a_id integer, val integer);
INSERT INTO compat_a VALUES (1), (2);
INSERT INTO compat_b VALUES (1, 10);
SELECT a.id, b.val FROM compat_a a, compat_b b
WHERE a.id = b.a_id(+) ORDER BY a.id;
