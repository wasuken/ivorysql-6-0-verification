CREATE EXTENSION IF NOT EXISTS dblink;
DROP TABLE IF EXISTS compat_autonomous;
CREATE TABLE compat_autonomous (id integer);
BEGIN;
INSERT INTO compat_autonomous VALUES (1);
DECLARE
    PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
    INSERT INTO compat_autonomous VALUES (2);
    COMMIT;
END;
/
ROLLBACK;
SELECT id FROM compat_autonomous ORDER BY id;
DROP TABLE compat_autonomous;
