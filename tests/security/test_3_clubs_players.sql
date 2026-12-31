-- Security test, piece 3: direct updates of clubs and players.
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin (it must be able to switch to the other roles):
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_3_clubs_players.sql

BEGIN;

------ Users A and B with a club each; club_c is free
INSERT INTO auth.users (id, email, raw_user_meta_data) VALUES
    ('00000000-0000-4000-8000-00000000000a', 'security-a@example.invalid', '{"username": "security_test_a"}'),
    ('00000000-0000-4000-8000-00000000000b', 'security-b@example.invalid', '{"username": "security_test_b"}');
UPDATE profiles SET credits_available = 5000 WHERE username LIKE 'security_test_%';

CREATE TEMP TABLE t (key TEXT PRIMARY KEY, id BIGINT);
GRANT SELECT ON t TO authenticated;
INSERT INTO t
SELECT 'club_' || chr(96 + rn::int), id FROM (
    SELECT id, ROW_NUMBER() OVER (ORDER BY id) AS rn
    FROM clubs WHERE username IS NULL AND id_multiverse = (SELECT MIN(id) FROM multiverses)
) c WHERE rn <= 3;

INSERT INTO t
SELECT 'player_' || right(t.key, 1) || rn, p.id
FROM t JOIN LATERAL (
    SELECT id, ROW_NUMBER() OVER (ORDER BY id) AS rn
    FROM players WHERE id_club = t.id AND username IS NULL AND date_retire IS NULL
) p ON rn <= 4
WHERE t.key LIKE 'club_%';

-- Without the triggers, to keep the players of the clubs
SET LOCAL session_replication_role = replica;
UPDATE clubs SET username = 'security_test_a', cash = 10000, id_coach = NULL, id_scout = NULL WHERE id = (SELECT id FROM t WHERE key = 'club_a');
UPDATE clubs SET username = 'security_test_b', cash = 10000, id_coach = NULL, id_scout = NULL WHERE id = (SELECT id FROM t WHERE key = 'club_b');
DELETE FROM transfers_bids WHERE id_player IN (SELECT id FROM t WHERE key LIKE 'player_%');
UPDATE players SET date_bid_end = NULL, transfer_price = NULL, transfer_status = NULL, expenses_missed = 500
WHERE id IN (SELECT id FROM t WHERE key LIKE 'player_%');
-- a2: retired. a3: embodied by B. a4: for sale, with a bid. b2: retired
UPDATE players SET date_retire = NOW() WHERE id IN (SELECT id FROM t WHERE key IN ('player_a2', 'player_b2'));
UPDATE players SET username = 'security_test_b', date_end_contract = NOW() + INTERVAL '50 days' WHERE id = (SELECT id FROM t WHERE key = 'player_a3');
UPDATE players SET date_bid_end = NOW() + INTERVAL '1 day', transfer_price = 1000, transfer_status = 'Transfered' WHERE id = (SELECT id FROM t WHERE key = 'player_a4');
INSERT INTO transfers_bids (id_player, id_club, amount, name_club)
SELECT (SELECT id FROM t WHERE key = 'player_a4'), id, 1000, name FROM clubs WHERE id = (SELECT id FROM t WHERE key = 'club_b');
SET LOCAL session_replication_role = origin;

------ Everything that must be refused.
-- An attempt is refused if it raises an error or changes no row.
CREATE TEMP TABLE attempts (n SERIAL, who TEXT, target TEXT, changes TEXT);
GRANT SELECT ON attempts TO authenticated;
INSERT INTO attempts (who, target, changes) VALUES
    -- B on the club of A, and on a free club
    ('b', 'club_a', 'name = ''Stolen club'''),
    ('b', 'club_a', 'username = ''security_test_b'''),
    ('b', 'club_a', 'username = NULL'),
    ('b', 'club_a', 'expenses_training_target = 0'),
    ('b', 'club_a', 'id_coach = NULL'),
    ('b', 'club_c', 'name = ''Free club'''),
    ('b', 'club_c', 'username = ''security_test_a'''),
    -- A on his own club
    ('a', 'club_a', 'cash = 999999'),
    ('a', 'club_a', 'elo_points = 9999'),
    ('a', 'club_a', 'id_league = 1'),
    ('a', 'club_a', 'username = NULL'),
    ('a', 'club_a', 'username = ''security_test_b'''),
    ('a', 'club_a', 'id_country = id_country + 1'),
    ('a', 'club_a', 'name = ''  '''),
    ('a', 'club_a', 'name = repeat(''x'', 41)'),
    ('a', 'club_a', 'expenses_training_target = -1'),
    ('a', 'club_a', 'expenses_training_target = 2000000000'),
    ('a', 'club_a', 'expenses_scouts_target = -1'),
    ('a', 'club_a', 'id_coach = (SELECT id FROM t WHERE key = ''player_a1'')'), -- Not retired
    ('a', 'club_a', 'id_coach = (SELECT id FROM t WHERE key = ''player_b2'')'), -- Other club
    ('a', 'club_a', 'id_scout = (SELECT id FROM t WHERE key = ''player_a1'')'),
    ('a', 'club_a', 'id_scout = (SELECT id FROM t WHERE key = ''player_b2'')'),
    -- B on a player of A
    ('b', 'player_a1', 'date_bid_end = NOW() + INTERVAL ''1 day'', transfer_price = 100, transfer_status = ''Fired'''),
    ('b', 'player_a1', 'training_coef = ''{0,0,0,0,0,0,0}'''),
    ('b', 'player_a1', 'notes = ''Hacked'''),
    ('b', 'player_a1', 'shirt_number = 1'),
    ('b', 'player_a1', 'date_end_contract = NOW()'),
    ('b', 'player_c1', 'notes = ''Player of a free club'''),
    -- A on his own player
    ('a', 'player_a1', 'keeper = 100'),
    ('a', 'player_a1', 'id_club = NULL'),
    ('a', 'player_a1', 'username = ''security_test_a'''),
    ('a', 'player_a1', 'expenses_missed = 0'),
    ('a', 'player_a1', 'date_bid_end = NOW() - INTERVAL ''1 day'', transfer_price = 100, transfer_status = ''Transfered'''),
    ('a', 'player_a1', 'date_bid_end = ''infinity'', transfer_price = 100, transfer_status = ''Transfered'''),
    ('a', 'player_a1', 'date_bid_end = NOW() + INTERVAL ''1 day'', transfer_price = 99, transfer_status = ''Transfered'''),
    ('a', 'player_a1', 'date_bid_end = NOW() + INTERVAL ''1 day'', transfer_price = -500, transfer_status = ''Transfered'''),
    ('a', 'player_a1', 'date_bid_end = NOW() + INTERVAL ''1 day'', transfer_price = NULL, transfer_status = ''Transfered'''),
    ('a', 'player_a1', 'date_bid_end = NOW() + INTERVAL ''1 day'', transfer_price = 100, transfer_status = ''Free Player'''),
    ('a', 'player_a1', 'date_bid_end = NOW() + INTERVAL ''1 day'', transfer_price = 100, transfer_status = NULL'),
    ('a', 'player_a1', 'expenses_missed_to_pay_in_priority = 501'),
    ('a', 'player_a1', 'expenses_missed_to_pay_in_priority = -1'),
    ('a', 'player_a1', 'training_coef = ''{1,1,1}'''),
    ('a', 'player_a1', 'training_coef = ''{-1,1,1,1,1,1,1}'''),
    ('a', 'player_a1', 'training_coef = ''{NULL,1,1,1,1,1,1}'''),
    ('a', 'player_a1', 'training_coef = ''{2000000000,2000000000,1,1,1,1,1}'''),
    ('a', 'player_a1', 'training_coef = ''{{1,1,1,1,1,1,1}}'''),
    ('a', 'player_a1', 'training_coef = ''{}'''),
    ('a', 'player_a1', 'shirt_number = 100'),
    ('a', 'player_a1', 'notes = repeat(''x'', 10001)'),
    -- A sale with a bid
    ('a', 'player_a4', 'date_bid_end = NULL'),
    ('a', 'player_a4', 'date_bid_end = date_bid_end + INTERVAL ''1 day'''),
    ('a', 'player_a4', 'transfer_price = 5000'),
    ('a', 'player_a4', 'transfer_status = ''Fired'''),
    -- a3 is in the club of A and embodied by B
    ('a', 'player_a3', 'date_end_contract = NOW()'),
    ('b', 'player_a3', 'date_bid_end = NOW() + INTERVAL ''1 day'', transfer_price = 100, transfer_status = ''Transfered'''),
    ('b', 'player_a3', 'shirt_number = 7'),
    ('b', 'player_a3', 'notes = ''Note of the club'''),
    ('b', 'player_a3', 'notes_small = ''X'''),
    ('b', 'player_a3', 'user_notes = repeat(''x'', 10001)'),
    ('a', 'player_a3', 'user_notes = ''Note of B'''),
    ('a', 'player_a1', 'user_notes = ''Not embodied'''),
    ('b', 'player_a3', 'training_coef = ''{0,0,0,0,0,0,1}'''),
    ('b', 'player_a3', 'expenses_missed_to_pay_in_priority = 100');

SET LOCAL ROLE authenticated;
DO $$
DECLARE
    attempt RECORD;
    sql_text TEXT;
    nb_rows INTEGER;
BEGIN
    FOR attempt IN SELECT * FROM attempts ORDER BY n LOOP
        PERFORM set_config('request.jwt.claims', format('{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000%s"}', attempt.who), TRUE);
        sql_text := format('UPDATE %s SET %s WHERE id = %s',
            CASE WHEN attempt.target LIKE 'club%' THEN 'clubs' ELSE 'players' END,
            attempt.changes, (SELECT id FROM t WHERE key = attempt.target));
        BEGIN
            EXECUTE sql_text;
            GET DIAGNOSTICS nb_rows = ROW_COUNT;
        EXCEPTION WHEN insufficient_privilege OR raise_exception OR check_violation THEN
            nb_rows := 0;
        END;
        IF nb_rows <> 0 THEN
            RAISE EXCEPTION USING ERRCODE = 'assert_failure',
                MESSAGE = format('FAIL: %s could run on %s: %s', attempt.who, attempt.target, sql_text);
        END IF;
    END LOOP;

    ---- Other operations
    FOREACH sql_text IN ARRAY ARRAY[
        'DELETE FROM players', 'DELETE FROM clubs', 'TRUNCATE players CASCADE', 'TRUNCATE clubs CASCADE',
        'INSERT INTO players DEFAULT VALUES', 'INSERT INTO clubs DEFAULT VALUES'
    ] LOOP
        BEGIN
            EXECUTE sql_text;
        EXCEPTION WHEN insufficient_privilege THEN CONTINUE;
        END;
        RAISE EXCEPTION USING ERRCODE = 'assert_failure', MESSAGE = 'FAIL: a user could run: ' || sql_text;
    END LOOP;
END $$;

------ What the app does must work
CREATE FUNCTION pg_temp.must_update(who TEXT, target TEXT, changes TEXT, expected TEXT) RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    tbl TEXT := CASE WHEN target LIKE 'club%' THEN 'clubs' ELSE 'players' END;
    target_id BIGINT := (SELECT id FROM t WHERE key = target);
    nb_rows INTEGER;
    is_ok BOOLEAN;
BEGIN
    PERFORM set_config('request.jwt.claims', format('{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000%s"}', who), TRUE);
    EXECUTE format('UPDATE %s SET %s WHERE id = %s', tbl, changes, target_id);
    GET DIAGNOSTICS nb_rows = ROW_COUNT;
    EXECUTE format('SELECT %s FROM %s WHERE id = %s', expected, tbl, target_id) INTO is_ok;
    IF nb_rows <> 1 OR is_ok IS NOT TRUE THEN
        RAISE EXCEPTION 'FAIL: % on %: % did not work', who, target, changes;
    END IF;
END $$;

DO $$
DECLARE
    a2 BIGINT := (SELECT id FROM t WHERE key = 'player_a2');
BEGIN
    ---- A manages his club
    PERFORM pg_temp.must_update('a', 'club_a', 'name = '' Security FC ''', 'name = ''Security FC''');
    PERFORM pg_temp.must_update('a', 'club_a', 'location = ''POINT(2.35 48.85)''', 'location IS NOT NULL');
    PERFORM pg_temp.must_update('a', 'club_a', 'expenses_training_target = 2000', 'expenses_training_target = 2000');
    PERFORM pg_temp.must_update('a', 'club_a', 'expenses_scouts_target = 800', 'expenses_scouts_target = 800');
    PERFORM pg_temp.must_update('a', 'club_a', 'id_coach = ' || a2, 'id_coach = ' || a2 || ' AND cash = 9000');
    PERFORM pg_temp.must_update('a', 'club_a', 'id_coach = NULL', 'id_coach IS NULL AND cash = 9000');
    PERFORM pg_temp.must_update('a', 'club_a', 'id_scout = ' || a2, 'id_scout = ' || a2);

    ---- A manages his players
    PERFORM pg_temp.must_update('a', 'player_a1', 'date_bid_end = NOW() + INTERVAL ''1 day'', transfer_price = 1000, transfer_status = ''Transfered''', 'date_bid_end > NOW() AND transfer_price = 1000');
    PERFORM pg_temp.must_update('a', 'player_a1', 'date_bid_end = NOW() + INTERVAL ''2 days'', transfer_price = 100, transfer_status = ''Fired''', 'transfer_status = ''Fired''');
    PERFORM pg_temp.must_update('a', 'player_a1', 'date_bid_end = NULL', 'date_bid_end IS NULL');
    PERFORM pg_temp.must_update('a', 'player_a1', 'training_coef = ''{1,2,3,4,5,6,7}''', 'training_coef[7] = 7');
    PERFORM pg_temp.must_update('a', 'player_a1', 'notes = ''Good'', notes_small = ''GK''', 'notes = ''Good'' AND notes_small = ''GK''');
    PERFORM pg_temp.must_update('a', 'player_a1', 'notes = NULL', 'notes IS NULL');
    PERFORM pg_temp.must_update('a', 'player_a1', 'shirt_number = 12, notes_small = ''CB''', 'shirt_number = 12');
    PERFORM pg_temp.must_update('a', 'player_a1', 'expenses_missed_to_pay_in_priority = 500', 'expenses_missed_to_pay_in_priority = 500');
    -- Still possible on a player who has a bid
    PERFORM pg_temp.must_update('a', 'player_a4', 'notes = ''Leaving soon''', 'notes = ''Leaving soon''');

    ---- B embodies a player of A; A still trains him
    PERFORM pg_temp.must_update('a', 'player_a3', 'training_coef = ''{0,0,0,0,0,0,1}''', 'training_coef[7] = 1');
    PERFORM pg_temp.must_update('a', 'player_a3', 'notes = ''Club''', 'notes = ''Club''');
    PERFORM pg_temp.must_update('b', 'player_a3', 'user_notes = ''Me''', 'user_notes = ''Me'' AND notes = ''Club''');
    PERFORM pg_temp.must_update('b', 'player_a3', 'date_end_contract = NOW() + INTERVAL ''10 years''', 'date_end_contract = NOW()'); -- The server sets the date

    ---- B stops embodying: the note is cleared, not the one of the club
    PERFORM players_handle_embodied_player((SELECT id FROM t WHERE key = 'player_a3'), 'security_test_b', FALSE, TRUE);
    IF (SELECT (username, user_notes, notes) FROM players WHERE id = (SELECT id FROM t WHERE key = 'player_a3')) IS DISTINCT FROM (NULL::text, ''::text, 'Club'::text) THEN
        RAISE EXCEPTION 'FAIL: the note was not cleared';
    END IF;

    ---- B takes the free club, as the app does
    PERFORM pg_temp.must_update('b', 'club_c', 'username = ''security_test_b'', id_country = id_country', 'username = ''security_test_b'' AND number_players >= 11');
END $$;
RESET ROLE;

------ The game loop is not restricted
SELECT set_config('request.jwt.claims', '', TRUE);
SET LOCAL ROLE postgres;
UPDATE clubs SET cash = cash + 1 WHERE id = (SELECT id FROM t WHERE key = 'club_a');
UPDATE players SET date_bid_end = NULL, transfer_status = 'Asked to leave' WHERE id = (SELECT id FROM t WHERE key = 'player_a4');
RESET ROLE;

SELECT 'PASS: piece 3, clubs and players' AS result;

ROLLBACK;
