-- Security test, piece 5: mails, chat, profiles, credits, read-only tables.
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin (it must be able to switch to the other roles):
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_5_mails_profiles.sql

BEGIN;

------ Users A, B and C; A has a club
INSERT INTO auth.users (id, email, raw_user_meta_data) VALUES
    ('00000000-0000-4000-8000-00000000000a', 'security-a@example.invalid', '{"username": "security_test_a"}'),
    ('00000000-0000-4000-8000-00000000000b', 'security-b@example.invalid', '{"username": "security_test_b"}'),
    ('00000000-0000-4000-8000-00000000000c', 'security-c@example.invalid', '{"username": "security_test_c"}');
CREATE TEMP TABLE t AS SELECT MIN(id) AS club_a, MAX(id) AS club_free, NULL::bigint AS game_mail, NULL::bigint AS player_a
    FROM clubs WHERE username IS NULL;
GRANT SELECT ON t TO authenticated;
SET LOCAL session_replication_role = replica;
UPDATE clubs SET username = 'security_test_a' WHERE id = (SELECT club_a FROM t);
DELETE FROM mails WHERE id_club_to = (SELECT club_a FROM t);
UPDATE t SET player_a = (SELECT MIN(id) FROM players WHERE id_club = club_a AND username IS NULL);
UPDATE players SET transfer_status = 'Asked to leave', transfer_price = 100, date_bid_end = NOW() + INTERVAL '1 day' WHERE id = (SELECT player_a FROM t);
DELETE FROM transfers_bids WHERE id_player = (SELECT player_a FROM t);
SET LOCAL session_replication_role = origin;
WITH m AS (INSERT INTO mails (id_club_to, sender_role, title, message) SELECT club_a, 'Treasurer', 'Game', 'Secret' FROM t RETURNING id)
UPDATE t SET game_mail = m.id FROM m;

CREATE FUNCTION pg_temp.run_as(who TEXT, command TEXT) RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE
    nb_rows INTEGER;
BEGIN
    PERFORM set_config('request.jwt.claims', format('{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000%s"}', who), TRUE);
    EXECUTE command;
    GET DIAGNOSTICS nb_rows = ROW_COUNT;
    RETURN nb_rows;
END $$;

SET LOCAL ROLE authenticated;

------ What the app does must work: exactly one row each
DO $$
DECLARE
    item RECORD;
    nb_rows INTEGER;
BEGIN
    FOR item IN SELECT * FROM (VALUES
        (1, 'b', 'INSERT INTO mails (id_club_to, username_from, title, message) SELECT club_a, ''security_test_b'', ''To club'', ''Hi'' FROM t'),
        (2, 'b', 'INSERT INTO mails (username_to, username_from, title, message) VALUES (''security_test_a'', ''security_test_b'', ''To user'', '''')'),
        (3, 'b', 'SELECT 1 FROM mails WHERE title = ''To user'' AND sender_role IS NULL'),
        (4, 'a', 'SELECT 1 FROM mails WHERE title = ''To club'''),
        (5, 'a', 'SELECT 1 FROM mails WHERE title = ''To user'''),
        (6, 'a', 'UPDATE mails SET is_read = TRUE, is_favorite = TRUE, date_delete = NOW() WHERE id = (SELECT game_mail FROM t)'),
        (7, 'a', 'UPDATE mails SET is_read = TRUE WHERE title = ''To user'''),
        (8, 'a', 'INSERT INTO messages (profile_id, content) VALUES (''00000000-0000-4000-8000-00000000000a'', ''Hello'')'),
        (9, 'b', 'SELECT 1 FROM messages JOIN profiles ON profiles.uuid_user = messages.profile_id WHERE content = ''Hello'' AND username = ''security_test_a'''),
        (10, 'a', 'UPDATE profiles SET id_default_club = (SELECT club_a FROM t) WHERE username = ''security_test_a'''),
        (11, 'a', 'UPDATE profiles SET date_delete = NOW() + INTERVAL ''30 days'' WHERE username = ''security_test_a'''),
        (12, 'a', 'UPDATE profiles SET date_delete = NULL WHERE username = ''security_test_a'''),
        (13, 'a', 'SELECT users_claim_free_credits()'),
        (14, 'a', 'SELECT 1 FROM profiles WHERE username = ''security_test_a'' AND credits_available = 500')
    ) AS s(n, who, command) ORDER BY n LOOP
        nb_rows := pg_temp.run_as(item.who, item.command);
        IF nb_rows <> 1 THEN
            RAISE EXCEPTION 'FAIL: % rows instead of 1: %', nb_rows, item.command;
        END IF;
    END LOOP;
END $$;

------ Everything that must be refused: an error, or no row
DO $$
DECLARE
    item RECORD;
    nb_rows INTEGER;
BEGIN
    FOR item IN SELECT * FROM (VALUES
        -- Mails
        ('b', 'SELECT 1 FROM mails WHERE id = (SELECT game_mail FROM t)'),
        ('c', 'SELECT 1 FROM mails'),
        ('b', 'UPDATE mails SET is_read = FALSE WHERE title = ''To user'''), -- The sender
        ('c', 'UPDATE mails SET date_delete = NOW()'),
        ('a', 'UPDATE mails SET message = ''Changed'' WHERE title = ''To user'''),
        ('a', 'DELETE FROM mails WHERE title = ''To user'''),
        ('c', 'INSERT INTO mails (username_to, username_from, title) VALUES (''security_test_a'', ''security_test_b'', ''Fake'')'),
        ('c', 'INSERT INTO mails (username_to, title) VALUES (''security_test_a'', ''Fake'')'),
        ('c', 'INSERT INTO mails (username_to, username_from, sender_role, title) VALUES (''security_test_a'', ''security_test_c'', ''Treasurer'', ''Fake'')'),
        ('c', 'INSERT INTO mails (username_to, username_from, is_transfer_info, title) VALUES (''security_test_a'', ''security_test_c'', TRUE, ''Fake'')'),
        ('c', 'INSERT INTO mails (username_from, title) VALUES (''security_test_c'', ''Nobody'')'),
        ('c', 'INSERT INTO mails (username_to, username_from, title) VALUES (''security_test_a'', ''security_test_c'', '' '')'),
        ('c', 'INSERT INTO mails (username_to, username_from, title, message) VALUES (''security_test_a'', ''security_test_c'', ''Long'', repeat(''x'', 10001))'),
        -- Chat
        ('b', 'INSERT INTO messages (profile_id, content) VALUES (''00000000-0000-4000-8000-00000000000a'', ''Fake'')'),
        ('b', 'UPDATE messages SET content = ''Changed'''),
        ('b', 'DELETE FROM messages'),
        -- Profiles and credits
        ('b', 'UPDATE profiles SET date_delete = NOW() WHERE username = ''security_test_a'''),
        ('b', 'UPDATE profiles SET credits_available = 9999 WHERE username = ''security_test_b'''),
        ('b', 'UPDATE profiles SET date_last_credits_claim = NULL WHERE username = ''security_test_b'''),
        ('b', 'UPDATE profiles SET username = ''admin'' WHERE username = ''security_test_b'''),
        ('b', 'UPDATE profiles SET id_default_club = (SELECT club_a FROM t) WHERE username = ''security_test_b'''),
        ('b', 'DELETE FROM profiles WHERE username = ''security_test_b'''),
        ('a', 'SELECT users_claim_free_credits()'), -- Second claim of the week
        -- Read-only tables
        ('a', 'INSERT INTO players_history (id_player, description) SELECT player_a, ''Best player ever'' FROM t'),
        ('a', 'INSERT INTO profile_events (uuid_user, description) VALUES (''00000000-0000-4000-8000-00000000000a'', ''Fake'')'),
        ('a', 'UPDATE games SET score_left = 10'),
        ('a', 'UPDATE multiverses SET speed = 100'),
        ('a', 'DELETE FROM leagues'),
        -- A player who asked to leave
        ('a', 'UPDATE players SET date_bid_end = NULL WHERE id = (SELECT player_a FROM t)'),
        ('a', 'UPDATE players SET transfer_status = ''Transfered'', transfer_price = 9999 WHERE id = (SELECT player_a FROM t)')
    ) AS s(who, command) LOOP
        BEGIN
            nb_rows := pg_temp.run_as(item.who, item.command);
        EXCEPTION WHEN insufficient_privilege OR raise_exception THEN
            nb_rows := 0;
        END;
        IF nb_rows <> 0 THEN
            RAISE EXCEPTION USING ERRCODE = 'assert_failure', MESSAGE = format('FAIL: %s could run: %s', item.who, item.command);
        END IF;
    END LOOP;

    ---- 20 mails a day: B already sent 2
    FOR i IN 3..20 LOOP
        PERFORM pg_temp.run_as('b', 'INSERT INTO mails (username_to, username_from, title) VALUES (''security_test_c'', ''security_test_b'', ''Spam'')');
    END LOOP;
    BEGIN
        PERFORM pg_temp.run_as('b', 'INSERT INTO mails (username_to, username_from, title) VALUES (''security_test_c'', ''security_test_b'', ''Spam'')');
        RAISE EXCEPTION USING ERRCODE = 'assert_failure', MESSAGE = 'FAIL: B sent 21 mails';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;
END $$;
RESET ROLE;

------ No table can be changed by users, except the expected ones; a new table is closed
DO $$
DECLARE
    found_items TEXT;
BEGIN
    SELECT string_agg(relname, ', ' ORDER BY relname) INTO found_items
    FROM pg_class
    WHERE relnamespace = 'public'::regnamespace AND relkind IN ('r', 'p', 'v')
    AND (has_any_column_privilege('authenticated', oid, 'INSERT, UPDATE') OR has_table_privilege('authenticated', oid, 'DELETE, TRUNCATE'));
    IF found_items IS DISTINCT FROM 'clubs, game_orders, games_teamcomp, mails, messages, players, players_favorite, players_poaching, profiles, transfers_embodied_players_offers' THEN
        RAISE EXCEPTION 'FAIL: users can write in: %', found_items;
    END IF;
END $$;

------ A week later: new credits. Then the accounts can be deleted
UPDATE profiles SET date_last_credits_claim = NOW() - INTERVAL '7 days' WHERE username = 'security_test_a';
SET LOCAL ROLE authenticated;
SELECT pg_temp.run_as('a', 'SELECT users_claim_free_credits()');
RESET ROLE;
SELECT set_config('request.jwt.claims', '', TRUE);
DO $$
BEGIN
    IF (SELECT credits_available FROM profiles WHERE username = 'security_test_a') <> 1000 THEN
        RAISE EXCEPTION 'FAIL: no new credits after a week';
    END IF;
    DELETE FROM auth.users WHERE id = '00000000-0000-4000-8000-00000000000b';
    IF (SELECT username_from FROM mails WHERE title = 'To club') IS NOT NULL THEN
        RAISE EXCEPTION 'FAIL: the deleted sender is still on the mail';
    END IF;
    DELETE FROM auth.users WHERE id = '00000000-0000-4000-8000-00000000000a';
    IF EXISTS (SELECT 1 FROM mails WHERE title = 'To user') THEN
        RAISE EXCEPTION 'FAIL: the mail to the deleted user is still there';
    END IF;
END $$;

SELECT 'PASS: piece 5, mails and profiles' AS result;

ROLLBACK;
