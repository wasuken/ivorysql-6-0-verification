CREATE TEMP TABLE compat_hierarchy (emp_id integer, mgr_id integer);
INSERT INTO compat_hierarchy VALUES (1, NULL), (2, 1), (3, 2);
SELECT emp_id, LEVEL FROM compat_hierarchy
START WITH mgr_id IS NULL CONNECT BY PRIOR emp_id = mgr_id;
