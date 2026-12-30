-- Security test, piece 1: what a visitor without an account can do.
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin (it must be able to switch to the other roles):
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_1_visitors.sql

BEGIN;

------ Privileges: nothing left on tables, columns, sequences and functions
DO $$
DECLARE
    found_items TEXT;
BEGIN
    SELECT string_agg(c.relname || ' ' || p.priv, ', ') INTO found_items
    FROM pg_class c
    CROSS JOIN unnest(ARRAY['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER']) AS p(priv)
    WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r','p','v','m')
    AND has_table_privilege('anon', c.oid, p.priv);
    IF found_items IS NOT NULL THEN
        RAISE EXCEPTION 'FAIL: anon has table privileges: %', found_items;
    END IF;

    SELECT string_agg(a.attrelid::regclass || '.' || a.attname || ' ' || p.priv, ', ') INTO found_items
    FROM pg_attribute a
    JOIN pg_class c ON c.oid = a.attrelid
    CROSS JOIN unnest(ARRAY['SELECT','INSERT','UPDATE','REFERENCES']) AS p(priv)
    WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r','p','v','m')
    AND a.attnum > 0 AND NOT a.attisdropped
    AND has_column_privilege('anon', c.oid, a.attnum, p.priv)
    AND NOT (c.relname = 'profiles' AND a.attname IN ('username', 'email') AND p.priv = 'SELECT');
    IF found_items IS NOT NULL THEN
        RAISE EXCEPTION 'FAIL: anon has column privileges: %', found_items;
    END IF;

    SELECT string_agg(c.relname, ', ') INTO found_items
    FROM pg_class c
    WHERE c.relnamespace = 'public'::regnamespace AND c.relkind = 'S'
    -- CASE: without it, PostgreSQL may run the check on tables and fail
    AND CASE WHEN c.relkind = 'S'
        THEN has_sequence_privilege('anon', c.oid, 'USAGE, SELECT, UPDATE') END;
    IF found_items IS NOT NULL THEN
        RAISE EXCEPTION 'FAIL: anon can use sequences: %', found_items;
    END IF;

    SELECT string_agg(p.proname, ', ') INTO found_items
    FROM pg_proc p
    WHERE p.pronamespace = 'public'::regnamespace
    AND has_function_privilege('anon', p.oid, 'EXECUTE');
    IF found_items IS NOT NULL THEN
        RAISE EXCEPTION 'FAIL: anon can call functions: %', found_items;
    END IF;

    ---- Logged-in users must not lose the functions of the app
    SELECT string_agg(p.proname, ', ') INTO found_items
    FROM pg_proc p
    WHERE p.pronamespace = 'public'::regnamespace
    AND p.proname IN ('transfers_handle_new_bid', 'players_handle_embodied_player',
        'player_change_shirt_number', 'teamcomp_copy_previous', 'players_create_player')
    AND NOT has_function_privilege('authenticated', p.oid, 'EXECUTE');
    IF found_items IS NOT NULL THEN
        RAISE EXCEPTION 'FAIL: logged-in users lost: %', found_items;
    END IF;
END $$;

------ Real attempts, as a visitor
SET LOCAL ROLE anon;
DO $$
DECLARE
    attempt TEXT;
BEGIN
    FOREACH attempt IN ARRAY ARRAY[
        'UPDATE public.clubs SET cash = 999999999 WHERE id = 1',
        'UPDATE public.players SET keeper = 100 WHERE id = 1',
        'DELETE FROM public.transfers_bids',
        'INSERT INTO public.mails (title, message) VALUES (''x'', ''x'')',
        'SELECT message FROM public.mails LIMIT 1',
        'SELECT credits_available FROM public.profiles LIMIT 1',
        'SELECT public.reset_project()',
        'CALL public.main_cron()'
    ] LOOP
        BEGIN
            EXECUTE attempt;
        EXCEPTION WHEN insufficient_privilege THEN
            CONTINUE; -- Refused, as expected
        END;
        RAISE EXCEPTION 'FAIL: a visitor could run: %', attempt;
    END LOOP;

    ---- The login and register pages must still work
    PERFORM username, email FROM public.profiles LIMIT 1;
END $$;
RESET ROLE;

------ Sign-up must still create the profile (done by the auth service's role)
SET LOCAL ROLE supabase_auth_admin;
INSERT INTO auth.users (id, email, raw_user_meta_data)
VALUES ('00000000-0000-4000-8000-000000000001', 'security-test@example.invalid',
    '{"username": "security_test_1"}');
RESET ROLE;
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE username = 'security_test_1') THEN
        RAISE EXCEPTION 'FAIL: sign-up did not create the profile';
    END IF;
END $$;

SELECT 'PASS: piece 1, visitors' AS result;

ROLLBACK;
