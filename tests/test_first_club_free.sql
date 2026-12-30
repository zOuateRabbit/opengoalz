-- Test: the first club of a user is free, the next ones cost 500 credits.
-- Changes nothing: everything is rolled back.
-- Run as supabase_admin (it must be able to switch to the other roles):
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_first_club_free.sql

BEGIN;

INSERT INTO auth.users (id, email, raw_user_meta_data) VALUES
    ('00000000-0000-4000-8000-00000000000a', 'security-a@example.invalid', '{"username": "security_test_a"}');
SELECT set_config('request.jwt.claims', '{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000a"}', TRUE);

------ First club, without credits: free
SET LOCAL ROLE authenticated;
UPDATE clubs SET username = 'security_test_a' WHERE id = (SELECT MIN(id) FROM clubs WHERE username IS NULL);
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM clubs WHERE username = 'security_test_a') <> 1 THEN
        RAISE EXCEPTION 'FAIL: the first club was not given';
    END IF;
    IF (SELECT (credits_available, credits_used) FROM profiles WHERE username = 'security_test_a') IS DISTINCT FROM (0, 0) THEN
        RAISE EXCEPTION 'FAIL: the first club was not free';
    END IF;

    ---- Second club, without credits: refused
    BEGIN
        UPDATE clubs SET username = 'security_test_a' WHERE id = (SELECT MIN(id) FROM clubs WHERE username IS NULL);
        RAISE EXCEPTION USING ERRCODE = 'assert_failure', MESSAGE = 'FAIL: second club without credits';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;
END $$;
RESET ROLE;

------ Second club, with credits: 500
UPDATE profiles SET credits_available = 600 WHERE username = 'security_test_a';
SET LOCAL ROLE authenticated;
UPDATE clubs SET username = 'security_test_a' WHERE id = (SELECT MIN(id) FROM clubs WHERE username IS NULL);
DO $$
BEGIN
    IF (SELECT (credits_available, credits_used) FROM profiles WHERE username = 'security_test_a') IS DISTINCT FROM (100, 500) THEN
        RAISE EXCEPTION 'FAIL: the second club did not cost 500 credits';
    END IF;
END $$;
RESET ROLE;

SELECT 'PASS: first club free' AS result;

ROLLBACK;
