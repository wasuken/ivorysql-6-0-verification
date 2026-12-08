SELECT 'departments', COUNT(*) FROM ivorysql_check_perf.departments
UNION ALL
SELECT 'employees', COUNT(*) FROM ivorysql_check_perf.employees
UNION ALL
SELECT 'salaries', COUNT(*) FROM ivorysql_check_perf.salaries
ORDER BY 1;
