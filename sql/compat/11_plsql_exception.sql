DECLARE
    user_error EXCEPTION;
BEGIN
    RAISE user_error;
EXCEPTION
    WHEN user_error THEN
        RAISE_APPLICATION_ERROR(-20001, 'compat user error');
END;
/
