\set ON_ERROR_STOP on
\set VERBOSITY verbose
CREATE TEMP TABLE failure04_tree (id integer, parent_id integer);
INSERT INTO failure04_tree VALUES (1, NULL), (2, 1), (3, 2);

\set ON_ERROR_STOP off
\echo === CONNECT BY first ===
SELECT id, LEVEL FROM failure04_tree
CONNECT BY PRIOR id = parent_id START WITH parent_id IS NULL;
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === START WITH first ===
SELECT id, LEVEL FROM failure04_tree
START WITH parent_id IS NULL CONNECT BY PRIOR id = parent_id;
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === PRIOR on parent_id, as requested: traverses in the reverse direction ===
SELECT id, LEVEL FROM failure04_tree
CONNECT BY id = PRIOR parent_id START WITH parent_id IS NULL;
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === Right-hand PRIOR with equivalent downward predicate ===
SELECT id, LEVEL FROM failure04_tree
CONNECT BY parent_id = PRIOR id START WITH parent_id IS NULL;
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === START WITH first, without LEVEL ===
SELECT id FROM failure04_tree
START WITH parent_id IS NULL CONNECT BY PRIOR id = parent_id;
\echo error=:ERROR sqlstate=:SQLSTATE

\echo === CONNECT BY only ===
SELECT id FROM failure04_tree CONNECT BY PRIOR id = parent_id;
\echo error=:ERROR sqlstate=:SQLSTATE

\set ON_ERROR_STOP on
\echo === Recursive CTE control ===
WITH RECURSIVE traversal(id, depth) AS (
    SELECT id, 1 FROM failure04_tree WHERE parent_id IS NULL
    UNION ALL
    SELECT child.id, ancestor.depth + 1
    FROM failure04_tree child JOIN traversal ancestor ON child.parent_id = ancestor.id
)
SELECT id, depth FROM traversal ORDER BY depth;
