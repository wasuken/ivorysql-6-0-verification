CREATE TEMP TABLE compat_left_set (val integer);
CREATE TEMP TABLE compat_right_set (val integer);
INSERT INTO compat_left_set VALUES (1), (1), (2), (3);
INSERT INTO compat_right_set VALUES (2), (4);
SELECT val FROM compat_left_set MINUS SELECT val FROM compat_right_set ORDER BY val;
