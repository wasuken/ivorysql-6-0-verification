BEGIN;
CREATE SCHEMA ivorysql_check_perf;
SET LOCAL search_path TO ivorysql_check_perf, public;

CREATE TABLE departments (dept_id integer PRIMARY KEY, name text NOT NULL);
CREATE TABLE employees (
    emp_id integer PRIMARY KEY,
    dept_id integer NOT NULL REFERENCES departments,
    hire_date date NOT NULL,
    name text NOT NULL,
    avg_salary numeric(14,2)
);
CREATE TABLE salaries (
    emp_id integer NOT NULL REFERENCES employees,
    amount numeric(14,2) NOT NULL,
    from_date date NOT NULL,
    PRIMARY KEY (emp_id, from_date)
);

INSERT INTO departments
SELECT n, 'Department ' || n FROM generate_series(1, 100) AS s(n);

INSERT INTO employees (emp_id, dept_id, hire_date, name)
SELECT n, (n - 1) % 100 + 1, DATE '2000-01-01' + (n % 7305), 'Employee ' || n
FROM generate_series(1, 1000000) AS s(n);

INSERT INTO salaries
SELECT emp_id, (4000000 + (emp_id::bigint * 7919 + revision * 263) % 9000000) / 100.0,
       hire_date + revision * 365
FROM employees
CROSS JOIN generate_series(0, 2) AS s(revision)
ORDER BY emp_id, revision;

ANALYZE departments;
ANALYZE employees;
ANALYZE salaries;
COMMIT;
