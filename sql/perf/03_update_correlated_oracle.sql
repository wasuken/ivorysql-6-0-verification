BEGIN;
\timing on
EXPLAIN (ANALYZE, BUFFERS)
UPDATE ivorysql_check_perf.employees e
SET avg_salary = (
    SELECT AVG(s.amount)
    FROM ivorysql_check_perf.salaries s
    WHERE s.emp_id = e.emp_id
);
\timing off
ROLLBACK;
