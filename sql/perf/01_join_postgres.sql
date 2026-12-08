\timing on
EXPLAIN (ANALYZE, BUFFERS)
SELECT d.dept_id, d.name, SUM(s.amount), AVG(s.amount), COUNT(*)
FROM ivorysql_check_perf.employees AS e
JOIN ivorysql_check_perf.salaries AS s ON s.emp_id = e.emp_id
JOIN ivorysql_check_perf.departments AS d ON e.dept_id = d.dept_id
GROUP BY d.dept_id, d.name
ORDER BY d.dept_id;
\timing off
