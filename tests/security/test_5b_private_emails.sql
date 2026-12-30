-- Security test, piece 5b: no email in the tables that users can read, and
-- signing up still works.
-- Changes nothing: everything is rolled back.
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_5b_private_emails.sql

BEGIN;

INSERT INTO auth.users (id, email, raw_user_meta_data) VALUES
    ('00000000-0000-4000-8000-00000000000a', 'security-a@example.invalid', '{"username": "security_test_a"}');

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND column_name ILIKE '%email%') THEN
        RAISE EXCEPTION 'FAIL: there are still emails in the public schema';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM profiles WHERE username = 'security_test_a') THEN
        RAISE EXCEPTION 'FAIL: the new user has no profile';
    END IF;
    IF has_table_privilege('authenticated', 'auth.users', 'SELECT') OR has_table_privilege('anon', 'auth.users', 'SELECT') THEN
        RAISE EXCEPTION 'FAIL: users can read auth.users';
    END IF;
END $$;

-- A visitor can still check that a username is free
SET LOCAL ROLE anon;
SELECT username FROM profiles WHERE username = 'security_test_a';
RESET ROLE;

SELECT 'PASS: piece 5b, private emails' AS result;

ROLLBACK;
