-- Security test, piece 2: functions called by logged-in users.
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin (it must be able to switch to the other roles):
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_2_functions.sql

BEGIN;

------ Only the functions of the app can be called
DO $$
DECLARE
    found_items TEXT;
BEGIN
    SELECT string_agg(proname, ', ' ORDER BY proname) INTO found_items
    FROM pg_proc
    WHERE pronamespace = 'public'::regnamespace
    AND has_function_privilege('authenticated', oid, 'EXECUTE');
    IF found_items IS DISTINCT FROM 'my_username, player_change_shirt_number, players_create_player, players_handle_embodied_player, players_increase_stats_from_training_points, teamcomp_copy_previous, transfers_handle_new_bid, transfers_handle_new_embodied_player_offer, users_claim_free_credits' THEN
        RAISE EXCEPTION 'FAIL: users can call: %', found_items;
    END IF;

    SELECT string_agg(proname, ', ') INTO found_items
    FROM pg_proc
    WHERE pronamespace = 'public'::regnamespace AND prosecdef AND proconfig IS NULL;
    IF found_items IS NOT NULL THEN
        RAISE EXCEPTION 'FAIL: SECURITY DEFINER without search_path: %', found_items;
    END IF;
END $$;

------ Two users, A and B, each with a club of the same multiverse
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

-- Clubs given without their trigger, to keep the players of the clubs
SET LOCAL session_replication_role = replica;
UPDATE clubs SET username = 'security_test_a', cash = 10000, scouts_weight = 7500 WHERE id = (SELECT id FROM t WHERE key = 'club_a');
UPDATE clubs SET username = 'security_test_b', cash = 10000, scouts_weight = 7500 WHERE id = (SELECT id FROM t WHERE key = 'club_b');
UPDATE players SET date_retire = NOW() WHERE id = (SELECT MIN(id) FROM players WHERE id_club = (SELECT id FROM t WHERE key = 'club_b')); -- Future coach
SET LOCAL session_replication_role = origin;

INSERT INTO t SELECT 'player_a', MIN(id) FROM players WHERE id_club = (SELECT id FROM t WHERE key = 'club_a') AND username IS NULL;
INSERT INTO t SELECT 'player_c', MIN(id) FROM players WHERE id_club = (SELECT id FROM t WHERE key = 'club_c') AND username IS NULL;
INSERT INTO t SELECT 'player_c2', MAX(id) FROM players WHERE id_club = (SELECT id FROM t WHERE key = 'club_c') AND username IS NULL;
INSERT INTO t SELECT 'teamcomp_a', MIN(id) FROM games_teamcomp WHERE id_club = (SELECT id FROM t WHERE key = 'club_a') AND season_number = 0;

-- player_c is for sale at 1000, player_c2 is not
DELETE FROM transfers_bids WHERE id_player IN (SELECT id FROM t WHERE key LIKE 'player_%');
UPDATE players SET date_bid_end = NOW() + INTERVAL '1 day', transfer_price = 1000 WHERE id = (SELECT id FROM t WHERE key = 'player_c');
UPDATE players SET date_bid_end = NULL WHERE id = (SELECT id FROM t WHERE key = 'player_c2');
UPDATE clubs SET revenues_transfers_expected = 0, expenses_transfers_expected = 0 WHERE id IN (SELECT id FROM t WHERE key LIKE 'club_%');

------ B tries to act for A
SELECT set_config('request.jwt.claims', '{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000b"}', TRUE);
SET LOCAL ROLE authenticated;
DO $$
DECLARE
    club_a BIGINT := (SELECT id FROM t WHERE key = 'club_a');
    club_b BIGINT := (SELECT id FROM t WHERE key = 'club_b');
    player_a BIGINT := (SELECT id FROM t WHERE key = 'player_a');
    player_c BIGINT := (SELECT id FROM t WHERE key = 'player_c');
    player_c2 BIGINT := (SELECT id FROM t WHERE key = 'player_c2');
    teamcomp_a BIGINT := (SELECT id FROM t WHERE key = 'teamcomp_a');
    attempt TEXT;
BEGIN
    FOREACH attempt IN ARRAY ARRAY[
        'CALL main_cron()',
        'SELECT reset_project()',
        'SELECT check_user_is(''security_test_b'')',
        format('SELECT club_create_players(%s)', club_b),
        format('SELECT transfers_handle_new_bid(%s, %s, 2000)', player_c, club_a),
        format('SELECT transfers_handle_new_bid(%s, %s, 2000, NULL, TRUE)', player_c, club_a),
        format('SELECT player_change_shirt_number(%s, %s, 10)', player_a, club_a),
        format('SELECT teamcomp_copy_previous(%s, -999)', teamcomp_a),
        format('SELECT transfers_handle_new_embodied_player_offer(%s, %s, 100::smallint)', player_c, club_a),
        format('SELECT players_handle_embodied_player(%s, ''security_test_a'', TRUE)', player_c),
        format('SELECT players_create_player(1, %s, 1, 15, NULL, NULL, ''Young Scouted'', 0, ARRAY[25,0,0,0,0,0,0])', club_a),
        'SELECT players_create_player(1, NULL, 1, 15, ''security_test_a'', NULL, NULL, 0, ARRAY[0,0,0,0,0,0,0])'
    ] LOOP
        BEGIN
            EXECUTE attempt;
        EXCEPTION WHEN insufficient_privilege THEN
            CONTINUE; -- Refused, as expected
        END;
        RAISE EXCEPTION 'FAIL: B could run: %', attempt;
    END LOOP;

    ---- Cheating for himself: refused with a normal error
    FOREACH attempt IN ARRAY ARRAY[
        format('SELECT players_create_player(1, %s, 1, 15, NULL, NULL, ''Young Scouted'', 0, ARRAY[100,100,100,100,100,100,100])', club_b),
        format('SELECT players_create_player(1, %s, 1, 15, NULL, NULL, ''Young Scouted'', 0, ARRAY[75,-50,0,0,0,0,0])', club_b),
        format('SELECT players_create_player(1, %s, 1, 25, NULL, 9, ''Striker'', 1)', club_b),
        'SELECT players_create_player(1, NULL, 1, 15)',
        format('SELECT transfers_handle_new_bid(%s, %s, 500)', player_c, club_b),
        format('SELECT transfers_handle_new_bid(%s, %s, 99999)', player_c, club_b),
        format('SELECT transfers_handle_new_bid(%s, %s, 2000)', player_c2, club_b),
        format('SELECT transfers_handle_new_bid(%s, %s, 2000, NULL, TRUE)', player_c2, club_b),
        format('SELECT players_handle_embodied_player(%s, ''security_test_b'', FALSE, TRUE)', player_c),
        format('SELECT players_handle_embodied_player(%s, ''security_test_b'', FALSE, FALSE, TRUE)', player_c)
    ] LOOP
        BEGIN
            EXECUTE attempt;
        EXCEPTION WHEN raise_exception THEN
            CONTINUE;
        END;
        RAISE EXCEPTION 'FAIL: B could cheat with: %', attempt;
    END LOOP;
END $$;

------ What the app does must work: A, with his own club
SELECT set_config('request.jwt.claims', '{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000a"}', TRUE);
DO $$
DECLARE
    club_a BIGINT := (SELECT id FROM t WHERE key = 'club_a');
    player_a BIGINT := (SELECT id FROM t WHERE key = 'player_a');
    player_c BIGINT := (SELECT id FROM t WHERE key = 'player_c');
    teamcomp_a BIGINT := (SELECT id FROM t WHERE key = 'teamcomp_a');
    new_player BIGINT;
    rec RECORD;
BEGIN
    PERFORM player_change_shirt_number(player_a, club_a, 42);
    IF (SELECT shirt_number FROM players WHERE id = player_a) IS DISTINCT FROM 42 THEN
        RAISE EXCEPTION 'FAIL: shirt number not changed';
    END IF;

    PERFORM teamcomp_copy_previous(teamcomp_a, -999);
    -- Direct update of a line-up, as the app does: its trigger must still work
    UPDATE games_teamcomp SET idgoalkeeper = player_a WHERE id = teamcomp_a;
    IF (SELECT idgoalkeeper FROM games_teamcomp WHERE id = teamcomp_a) IS DISTINCT FROM player_a THEN
        RAISE EXCEPTION 'FAIL: line-up not changed';
    END IF;

    ---- Scouted player: the server ignores the age, country and multiverse sent
    new_player := players_create_player(999, club_a, 999, 30, 'security_test_b', 9, 'Coach', 0, ARRAY[5,5,5,5,5,0,0]);
    SELECT p.*, c.id_multiverse AS club_multiverse INTO rec FROM players p JOIN clubs c ON c.id = p.id_club WHERE p.id = new_player;
    IF rec.id_club IS DISTINCT FROM club_a OR rec.username IS NOT NULL OR rec.notes_small <> 'SCOUT' OR rec.id_multiverse <> rec.club_multiverse THEN
        RAISE EXCEPTION 'FAIL: wrong scouted player: %', rec;
    END IF;
    BEGIN
        PERFORM players_create_player(1, club_a, 1, 15, NULL, NULL, 'Young Scouted', 0, ARRAY[25,0,0,0,0,0,0]);
        RAISE EXCEPTION USING ERRCODE = 'assert_failure', MESSAGE = 'FAIL: scouted a second player without enough scouts';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;

    ---- Embodied player, then training points
    new_player := players_create_player(rec.id_multiverse, NULL, rec.id_country, 15, 'security_test_a', NULL, NULL, 0, ARRAY[100,100,100,100,100,100,100], 'Test', 'Player');
    SELECT * INTO rec FROM players WHERE id = new_player;
    IF rec.username IS DISTINCT FROM 'security_test_a' OR rec.keeper <> 0 THEN
        RAISE EXCEPTION 'FAIL: wrong embodied player: %', rec;
    END IF;
    IF (SELECT credits_available FROM profiles WHERE username = 'security_test_a') <> 4500 THEN
        RAISE EXCEPTION 'FAIL: the embodied player did not cost 500 credits';
    END IF;
    PERFORM players_increase_stats_from_training_points(new_player, ARRAY[2,0,0,0,0,0,0], '00000000-0000-4000-8000-00000000000a');
    IF (SELECT keeper FROM players WHERE id = new_player) <> 2 THEN
        RAISE EXCEPTION 'FAIL: training points not used';
    END IF;
    BEGIN
        PERFORM players_increase_stats_from_training_points(new_player, ARRAY[50,-49,0,0,0,0,0], '00000000-0000-4000-8000-00000000000a');
        RAISE EXCEPTION USING ERRCODE = 'assert_failure', MESSAGE = 'FAIL: negative training points accepted';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;

    ---- B sends the id of A to train his player: the server uses the real one
    PERFORM set_config('request.jwt.claims', '{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000b"}', TRUE);
    BEGIN
        PERFORM players_increase_stats_from_training_points(new_player, ARRAY[1,0,0,0,0,0,0], '00000000-0000-4000-8000-00000000000a');
        RAISE EXCEPTION USING ERRCODE = 'assert_failure', MESSAGE = 'FAIL: B trained the player of A';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;

    ---- B's club makes an offer to the embodied player of A, who accepts it
    PERFORM transfers_handle_new_embodied_player_offer(new_player, (SELECT id FROM t WHERE key = 'club_b'),
        (SELECT expenses_target FROM players WHERE id = new_player)::smallint);
    PERFORM set_config('request.jwt.claims', '{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000a"}', TRUE);
    UPDATE transfers_embodied_players_offers SET is_accepted = TRUE WHERE id_player = new_player;
    IF (SELECT id_club FROM players WHERE id = new_player) IS DISTINCT FROM (SELECT id FROM t WHERE key = 'club_b') THEN
        RAISE EXCEPTION 'FAIL: the accepted offer did not move the player';
    END IF;

    ---- Embody an existing player, then stop
    PERFORM players_handle_embodied_player((SELECT id FROM t WHERE key = 'player_c2'), 'security_test_a', TRUE);
    PERFORM players_handle_embodied_player((SELECT id FROM t WHERE key = 'player_c2'), 'security_test_a', FALSE, TRUE);
END $$;

------ Bids: who leads, for how much, and the cash of everyone after each step
DO $$
DECLARE
    club_a BIGINT := (SELECT id FROM t WHERE key = 'club_a');
    club_b BIGINT := (SELECT id FROM t WHERE key = 'club_b');
    club_c BIGINT := (SELECT id FROM t WHERE key = 'club_c');
    player_c BIGINT := (SELECT id FROM t WHERE key = 'player_c');
    step RECORD;
    got RECORD;
BEGIN
    FOR step IN SELECT * FROM (VALUES
        -- step, bidder, amount, max price => leader, price
        (1, 'a', 1000, NULL::int, 'a', 1000), -- First bid, at the price asked
        (2, 'b', 1010, NULL,      'b', 1010), -- A must get his 1000 back
        (3, 'a', 1100, 2000,      'a', 1100), -- A has a max price
        (4, 'b', 1500, NULL,      'a', 1515), -- A stays the leader and pays, not B
        (5, 'b', 1600, 1990,      'a', 2000), -- 1990 + 1% is over the max price of A: stops at 2000
        (6, 'b', 2100, 3000,      'b', 2100), -- B goes higher
        (7, 'a', 2200, 4000,      'a', 3030), -- A pays 1% more than the max price of B
        (8, 'a', 3500, NULL,      'a', 3500)  -- A raises his own bid: only pays the difference
    ) AS s(n, bidder, amount, max_price, leader, price) ORDER BY n
    LOOP
        PERFORM set_config('request.jwt.claims', format('{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000%s"}', step.bidder), TRUE);
        PERFORM transfers_handle_new_bid(player_c, CASE step.bidder WHEN 'a' THEN club_a ELSE club_b END, step.amount, step.max_price);

        SELECT
            (SELECT CASE id_club WHEN club_a THEN 'a' WHEN club_b THEN 'b' END FROM transfers_bids WHERE id_player = player_c ORDER BY id DESC LIMIT 1) AS leader,
            (SELECT amount FROM transfers_bids WHERE id_player = player_c ORDER BY id DESC LIMIT 1) AS price,
            (SELECT cash FROM clubs WHERE id = club_a) AS cash_a,
            (SELECT cash FROM clubs WHERE id = club_b) AS cash_b,
            (SELECT expenses_transfers_expected FROM clubs WHERE id = club_a) AS expected_a,
            (SELECT expenses_transfers_expected FROM clubs WHERE id = club_b) AS expected_b,
            (SELECT revenues_transfers_expected FROM clubs WHERE id = club_c) AS expected_c,
            (SELECT transfer_price FROM players WHERE id = player_c) AS transfer_price
        INTO got;

        IF got.leader IS DISTINCT FROM step.leader OR got.price <> step.price OR got.transfer_price <> step.price
        OR got.cash_a <> 10000 - (CASE step.leader WHEN 'a' THEN step.price ELSE 0 END)
        OR got.cash_b <> 10000 - (CASE step.leader WHEN 'b' THEN step.price ELSE 0 END)
        OR got.expected_a <> (CASE step.leader WHEN 'a' THEN step.price ELSE 0 END)
        OR got.expected_b <> (CASE step.leader WHEN 'b' THEN step.price ELSE 0 END)
        OR got.expected_c <> step.price THEN
            RAISE EXCEPTION 'FAIL: bid %, expected leader % at %, got %', step.n, step.leader, step.price, got;
        END IF;
    END LOOP;

    ---- Each one only sees their own max prices
    FOR step IN SELECT * FROM (VALUES ('a', '{2000,4000}'::bigint[]), ('b', '{1990,3000}'::bigint[])) AS s(who, prices) LOOP
        PERFORM set_config('request.jwt.claims', format('{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000%s"}', step.who), TRUE);
        IF EXISTS (SELECT 1 FROM transfers_bids_max_prices JOIN transfers_bids ON transfers_bids.id = id_bid
            WHERE id_player = player_c AND max_price <> ALL(step.prices))
        OR NOT EXISTS (SELECT 1 FROM transfers_bids_max_prices WHERE max_price = step.prices[2]) THEN
            RAISE EXCEPTION 'FAIL: % sees the wrong max prices', step.who;
        END IF;
    END LOOP;
END $$;
RESET ROLE;

------ Direct updates by the app whose triggers call closed functions
SELECT set_config('request.jwt.claims', '{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000b"}', TRUE);
SET LOCAL ROLE authenticated;
DO $$
DECLARE
    club_c BIGINT := (SELECT id FROM t WHERE key = 'club_c');
    club_b BIGINT := (SELECT id FROM t WHERE key = 'club_b');
BEGIN
    ---- B takes a second club: new team, and 500 credits
    UPDATE clubs SET username = 'security_test_b' WHERE id = club_c;
    IF (SELECT COUNT(*) FROM players WHERE id_club = club_c) < 11 THEN
        RAISE EXCEPTION 'FAIL: the new club has no team';
    END IF;
    IF (SELECT credits_available FROM profiles WHERE username = 'security_test_b') <> 4500 THEN
        RAISE EXCEPTION 'FAIL: the second club did not cost 500 credits';
    END IF;

    ---- B changes his coach
    UPDATE clubs SET id_coach = (SELECT MIN(id) FROM players WHERE id_club = club_b) WHERE id = club_b;
END $$;
RESET ROLE;

------ The game loop is not logged in: it must not be restricted
SELECT set_config('request.jwt.claims', '', TRUE);
SET LOCAL ROLE postgres;
DO $$
BEGIN
    PERFORM players_create_player(
        inp_id_multiverse := c.id_multiverse, inp_id_club := c.id, inp_id_country := c.id_country,
        inp_age := 20, inp_shirt_number := 9)
    FROM clubs c WHERE c.id = (SELECT id FROM t WHERE key = 'club_c');
    PERFORM transfers_handle_new_bid((SELECT id FROM t WHERE key = 'player_a'), (SELECT id FROM t WHERE key = 'club_b'), 100, 500, TRUE);
END $$;
RESET ROLE;

SELECT 'PASS: piece 2, functions' AS result;

ROLLBACK;
