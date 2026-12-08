BEGIN;
\timing on
EXPLAIN (ANALYZE, BUFFERS)
UPDATE ivorysql_check_perf.salaries
SET amount = amount * 1.1
WHERE emp_id % 5 <> 0;
\timing off
ROLLBACK;
