\set ON_ERROR_STOP on
\set VERBOSITY verbose
CREATE TEMP TABLE failure09_left (v integer, label varchar2(5));
CREATE TEMP TABLE failure09_right (v integer, label varchar2(5));
INSERT INTO failure09_left VALUES (1, 'a'), (1, 'a'), (2, 'b'), (3, 'c');
INSERT INTO failure09_right VALUES (2, 'b'), (4, 'd');

\set ON_ERROR_STOP off
\echo === Minimal DUAL ===
SELECT 1 FROM DUAL MINUS SELECT 1 FROM DUAL;
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === Table baseline with ORDER BY ===
SELECT v FROM failure09_left MINUS SELECT v FROM failure09_right ORDER BY v;
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === Remove ORDER BY ===
SELECT v FROM failure09_left MINUS SELECT v FROM failure09_right;
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === Add operand parentheses; retain ORDER BY ===
(SELECT v FROM failure09_left) MINUS (SELECT v FROM failure09_right) ORDER BY v;
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === Use VARCHAR2 column; retain ORDER BY ===
SELECT label FROM failure09_left MINUS SELECT label FROM failure09_right ORDER BY label;
\echo error=:ERROR sqlstate=:SQLSTATE

\set ON_ERROR_STOP on
\echo === EXCEPT controls for DUAL and actual tables ===
SELECT 1 FROM DUAL EXCEPT SELECT 1 FROM DUAL;
SELECT v FROM failure09_left EXCEPT SELECT v FROM failure09_right ORDER BY v;
SELECT label FROM failure09_left EXCEPT SELECT label FROM failure09_right ORDER BY label;
