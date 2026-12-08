\timing on
EXPLAIN (ANALYZE, BUFFERS)
SELECT d.dept_id, d.name, SUM(s.amount), AVG(s.amount), COUNT(*)
FROM ivorysql_check_perf.employees e, ivorysql_check_perf.salaries s,
     ivorysql_check_perf.departments d
WHERE s.emp_id = e.emp_id AND e.dept_id = d.dept_id
GROUP BY d.dept_id, d.name
ORDER BY d.dept_id;
\timing off
