-- Test: a rewritten function of the games or the transfers gives exactly the same
-- results as the live one. The same situations are played twice, with the same
-- random numbers: with the live functions, then with the new ones. Then each
-- column of each table is compared.
-- Changes nothing: everything is rolled back. Run as supabase_admin, with the
-- file of the new function:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -v new=../sql/functions/....sql -f test_same_results.sql
-- Without "new", the live functions are played twice: it must pass too.
-- A rewrite must ask for its random numbers in the same order as before.
--
-- Covered: simulate_game_main, simulate_game_set_is_played and
-- transfers_handle_transfers, with what they call.

BEGIN ISOLATION LEVEL REPEATABLE READ; -- Both plays see the same data

-- Same order as the engine, to never block each other
LOCK TABLE multiverses IN SHARE ROW EXCLUSIVE MODE;
-- The random numbers go to the same rows each time
SET LOCAL synchronize_seqscans = off;
SET LOCAL max_parallel_workers_per_gather = 0;
SET LOCAL client_min_messages = warning;

------ Plays again a game of the past
CREATE FUNCTION pg_temp.replay(inp_game BIGINT) RETURNS games LANGUAGE plpgsql AS $$
DECLARE
    game games;
BEGIN
    UPDATE games SET date_end = NULL, is_playing = NULL, score_penalty_left = NULL, score_penalty_right = NULL
    WHERE id = inp_game RETURNING * INTO game;
    UPDATE games_teamcomp SET is_played = FALSE
    WHERE id_club IN (game.id_club_left, game.id_club_right)
    AND season_number = game.season_number AND week_number = game.week_number;
    PERFORM simulate_game_main(inp_game);
    PERFORM simulate_game_set_is_played(inp_game);
    SELECT * INTO game FROM games WHERE id = inp_game;
    RETURN game;
END $$;

------ A manager takes the club, and orders two substitutions for this game
CREATE FUNCTION pg_temp.give_to_manager(inp_club BIGINT, inp_game BIGINT) RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE
    id_line_up BIGINT;
    ids BIGINT[];
BEGIN
    SET LOCAL session_replication_role = replica;
    UPDATE clubs SET username = (SELECT MIN(username) FROM profiles) WHERE id = inp_club;
    SET LOCAL session_replication_role = origin;
    IF inp_game IS NOT NULL THEN
        SELECT games_teamcomp.id INTO id_line_up FROM games_teamcomp JOIN games USING (season_number, week_number)
        WHERE games.id = inp_game AND id_club = inp_club;
        PERFORM teamcomp_check_and_try_populate_if_error(id_line_up);
        ids := teamcomp_fetch_players_id(id_line_up);
        INSERT INTO game_orders (id_teamcomp, id_player_out, id_player_in, minute, condition) VALUES
            (id_line_up, COALESCE(ids[12], ids[14]), ids[15], 30, NULL),
            (id_line_up, ids[1], ids[16], 60, NULL);
    END IF;
END $$;

------ What the next games would hide: the leagues of next season, after each result
CREATE TEMP TABLE promotions (id_game BIGINT, number INT, clubs JSONB);

------ All the situations
CREATE FUNCTION pg_temp.play() RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE
    loc_multiverse BIGINT := (SELECT MIN(id) FROM multiverses);
    bots BIGINT[]; -- Clubs without a manager
    sales BIGINT[] := '{}'; -- Players with two bids
    others BIGINT[] := '{}'; -- Players whose sale ends without a bid
    ids BIGINT[];
    past BIGINT[]; -- Games of the past
    game games;
    item RECORD;
    id_club_test BIGINT;
    id_player_test BIGINT;
BEGIN
    PERFORM SETSEED(0.42);
    -- The new rows get the same ids each time. Undone by the rollback
    FOR item IN SELECT table_name, pg_get_serial_sequence('public.' || table_name, 'id') AS seq
        FROM information_schema.columns JOIN pg_class ON pg_class.oid = ('public.' || table_name)::regclass AND relkind = 'r'
        WHERE table_schema = 'public' AND column_name = 'id' ORDER BY table_name
    LOOP
        CONTINUE WHEN item.seq IS NULL;
        EXECUTE FORMAT('SELECT COALESCE(MAX(id), 0) + 1 FROM public.%I', item.table_name) INTO id_player_test;
        EXECUTE FORMAT('ALTER SEQUENCE %s RESTART WITH %s', item.seq, id_player_test);
    END LOOP;

    SELECT ARRAY_AGG(id ORDER BY id) INTO bots FROM clubs WHERE id_multiverse = loc_multiverse AND username IS NULL;

    ---------- 1. Transfers: a club with a manager, then one without
    UPDATE clubs SET cash = 1000000 WHERE id IN (bots[1], bots[2]);
    PERFORM pg_temp.give_to_manager(bots[3], NULL);
    FOREACH id_club_test IN ARRAY bots[3:4] LOOP
        SELECT ARRAY_REMOVE(teamcomp_fetch_players_id(id), NULL) INTO ids FROM games_teamcomp
        WHERE id_club = id_club_test AND season_number = 0 AND week_number = 1;
        UPDATE players SET transfer_status = 'Transfered' WHERE id IN (ids[1], ids[2]);
        UPDATE players SET transfer_status = 'Fired' WHERE id IN (ids[3], ids[4]);
        UPDATE players SET transfer_status = 'Asked to leave' WHERE id = ids[5];
        UPDATE players SET date_end_contract = NOW() - INTERVAL '1 hour' WHERE id = ids[6];
        sales := sales || ids[1] || ids[3];
        others := others || ids[2] || ids[4] || ids[5];
    END LOOP;
    -- Without a club: two with bids, three without, and one who stops playing
    SELECT ARRAY_AGG(id ORDER BY id) INTO ids FROM (
        SELECT id FROM players WHERE id_multiverse = loc_multiverse AND id_club IS NULL AND date_retire IS NULL
        AND username IS NULL ORDER BY id LIMIT 6) AS free_players;
    UPDATE players SET transfer_status = 'Free Player', date_arrival = NOW() - INTERVAL '1 day', motivation = 80 WHERE id = ANY(ids);
    UPDATE players SET date_arrival = NOW() - INTERVAL '10 years' WHERE id = ids[3];
    UPDATE players SET motivation = 5 WHERE id = ids[6];
    sales := sales || ids[1:2];
    others := others || ids[3:6];

    DELETE FROM transfers_bids WHERE id_player = ANY(sales || others);
    UPDATE players SET date_bid_end = NOW() + INTERVAL '1 day', transfer_price = 100 WHERE id = ANY(sales || others);
    FOREACH id_player_test IN ARRAY sales LOOP
        PERFORM transfers_handle_new_bid(id_player_test, bots[1], 1000);
        PERFORM transfers_handle_new_bid(id_player_test, bots[2], 2000);
    END LOOP;
    DELETE FROM players_favorite WHERE id_player = ANY(sales || others);
    DELETE FROM players_poaching WHERE id_player = ANY(sales || others);
    INSERT INTO players_favorite (id_club, id_player) SELECT bots[5], id FROM UNNEST(sales || others) AS id ORDER BY id;
    INSERT INTO players_poaching (id_club, id_player, investment_target, affinity)
        SELECT club, id, 0, 50 FROM UNNEST(sales || others) AS id, UNNEST(ARRAY[bots[2], bots[6]]) AS club ORDER BY id, club;
    UPDATE players SET date_bid_end = NOW() - INTERVAL '1 minute' WHERE id = ANY(sales || others);

    PERFORM transfers_handle_transfers(ARRAY[loc_multiverse]);

    IF (SELECT COUNT(*) FROM players WHERE id = ANY(sales) AND id_club = bots[2]) <> 6
    OR (SELECT COUNT(*) FROM players WHERE id = ANY(others) AND id_club IS NOT NULL) <> 2
    OR (SELECT date_retire FROM players WHERE id = ids[6]) IS NULL THEN
        RAISE EXCEPTION 'FAIL: the sales did not end as planned';
    END IF;

    ---------- 2. Each kind of game already played, with each result
    FOR item IN
        SELECT kinds.id, score.* FROM (
            SELECT DISTINCT ON (id_games_description) id, id_games_description FROM games
            WHERE id_multiverse = loc_multiverse AND is_playing = FALSE ORDER BY id_games_description, id DESC) AS kinds,
        (VALUES (1, 4, 1, NULL, NULL, FALSE), (2, 1, 3, NULL, NULL, FALSE), (3, 1, 1, NULL, NULL, FALSE),
            (4, 2, 2, 4, 3, FALSE), (5, 0, 3, NULL, NULL, TRUE)
        ) AS score(number, score_l, score_r, penalty_l, penalty_r, forfeit_l)
        ORDER BY id_games_description, number
    LOOP
        UPDATE games SET is_playing = TRUE, score_left = item.score_l, score_right = item.score_r,
            score_penalty_left = item.penalty_l, score_penalty_right = item.penalty_r, is_left_forfeit = item.forfeit_l,
            score_cumul_with_penalty_left = item.score_l + COALESCE(item.penalty_l, 0) / 1000.0,
            score_cumul_with_penalty_right = item.score_r + COALESCE(item.penalty_r, 0) / 1000.0
        WHERE id = item.id;
        UPDATE clubs SET pos_league_next_season = NULL, id_league_next_season = id_league
        WHERE id_multiverse = loc_multiverse AND (pos_league_next_season IS NOT NULL OR id_league_next_season <> id_league);
        PERFORM simulate_game_set_is_played(item.id);
        INSERT INTO promotions SELECT item.id, item.number, JSONB_AGG(JSONB_BUILD_ARRAY(id, pos_league_next_season, id_league_next_season) ORDER BY id)
        FROM clubs WHERE id_multiverse = loc_multiverse AND (pos_league_next_season IS NOT NULL OR id_league_next_season <> id_league);
    END LOOP;

    ---------- 3. Whole games
    SELECT ARRAY_AGG(id ORDER BY id) INTO past FROM (
        SELECT id FROM games WHERE id_multiverse = loc_multiverse AND is_playing = FALSE AND week_number = 1
        AND NOT (id_club_left = ANY(bots[1:6]) OR id_club_right = ANY(bots[1:6]))
        ORDER BY season_number DESC, id LIMIT 6) AS league_games;
    -- Without managers, then a manager on the left, and on the right
    PERFORM pg_temp.replay(past[1]);
    PERFORM pg_temp.give_to_manager((SELECT id_club_left FROM games WHERE id = past[2]), past[2]);
    PERFORM pg_temp.replay(past[2]);
    PERFORM pg_temp.give_to_manager((SELECT id_club_right FROM games WHERE id = past[3]), past[3]);
    PERFORM pg_temp.replay(past[3]);
    IF (SELECT COUNT(DISTINCT id_teamcomp) FROM game_orders WHERE created_at = NOW() AND minute_real IS NOT NULL) <> 2 THEN
        RAISE EXCEPTION 'FAIL: the orders of the managers are not played';
    END IF;

    -- No players on the left, then on both sides, then on the right
    SELECT * INTO game FROM games WHERE id = past[4];
    UPDATE players SET id_club = NULL WHERE id_club = game.id_club_left;
    game := pg_temp.replay(past[4]);
    IF NOT game.is_left_forfeit OR game.is_right_forfeit THEN RAISE EXCEPTION 'FAIL: no forfeit on the left'; END IF;
    UPDATE players SET id_club = NULL WHERE id_club = game.id_club_right;
    game := pg_temp.replay(past[4]);
    IF NOT game.is_left_forfeit OR NOT game.is_right_forfeit THEN RAISE EXCEPTION 'FAIL: no forfeit on both sides'; END IF;
    SELECT * INTO game FROM games WHERE id = past[5];
    UPDATE players SET id_club = NULL WHERE id_club = game.id_club_right;
    game := pg_temp.replay(past[5]);
    IF game.is_left_forfeit OR NOT game.is_right_forfeit THEN RAISE EXCEPTION 'FAIL: no forfeit on the right'; END IF;

    -- Two legs: the first score is given to the return game
    SELECT * INTO game FROM games WHERE id_multiverse = loc_multiverse AND is_playing = FALSE AND id_games_description = 212
    ORDER BY id DESC LIMIT 1;
    PERFORM pg_temp.replay(game.is_return_game_id_game_first_round);
    PERFORM pg_temp.replay(game.id);

    -- Cup game: again until the penalties
    SELECT * INTO game FROM games WHERE id_multiverse = loc_multiverse AND is_playing = FALSE AND is_cup
    AND is_return_game_id_game_first_round IS NULL ORDER BY id DESC LIMIT 1;
    FOR i IN 1..50 LOOP
        game := pg_temp.replay(game.id);
        EXIT WHEN game.score_penalty_left IS NOT NULL;
    END LOOP;
    IF game.score_penalty_left IS NULL THEN RAISE EXCEPTION 'FAIL: no game with penalties'; END IF;
END $$;

------ One number for each column, from all the rows written since the start
CREATE FUNCTION pg_temp.fingerprint() RETURNS JSONB LANGUAGE plpgsql AS $$
DECLARE
    got JSONB := (SELECT JSONB_BUILD_OBJECT('promotions after each game', MD5(STRING_AGG(CONCAT(id_game, ' ', number, clubs), ',' ORDER BY id_game, number))) FROM promotions);
    one JSONB;
    item RECORD;
    rows_left BIGINT;
BEGIN
    FOR item IN SELECT relname FROM pg_stat_xact_user_tables
        WHERE schemaname = 'public' AND n_tup_ins + n_tup_upd + n_tup_del > 0 ORDER BY relname
    LOOP
        EXECUTE FORMAT($q$
            SELECT JSONB_OBJECT_AGG(%1$L || '.' || key, hash) FROM (
                SELECT key, SUM(HASHTEXTEXTENDED(CONCAT(COALESCE(line->>%2$L, line->>'id', line->>'uuid_user', line->>'id_bid'), ':', COALESCE(value, 'NULL')), 0)::NUMERIC)::TEXT AS hash
                FROM (SELECT TO_JSONB(t) AS line FROM public.%1$I AS t
                    WHERE xmin::TEXT::BIGINT >= pg_current_xact_id()::xid::TEXT::BIGINT) AS lines, JSONB_EACH_TEXT(line)
                WHERE key <> 'id' OR %2$L = 'id'
                GROUP BY key) AS hashes $q$, item.relname,
            -- The players of a club get their lines of history in any order
            CASE WHEN item.relname = 'players_history' THEN 'id_player' ELSE 'id' END) INTO one;
        EXECUTE FORMAT('SELECT COUNT(*) FROM public.%I', item.relname) INTO rows_left;
        got := got || COALESCE(one, '{}') || JSONB_BUILD_OBJECT(item.relname || ' (number of rows)', rows_left);
    END LOOP;
    RETURN got;
END $$;

SAVEPOINT start_of_test;

SELECT pg_temp.play();
SELECT pg_temp.fingerprint() AS live_results \gset

ROLLBACK TO SAVEPOINT start_of_test;

\if :{?new}
\i :new
\endif

SELECT pg_temp.play();
SELECT pg_temp.fingerprint() AS new_results \gset

SELECT SET_CONFIG('test.live', :'live_results', TRUE), SET_CONFIG('test.new', :'new_results', TRUE) \gset ignored_

DO $$
DECLARE
    wrong TEXT;
BEGIN
    SELECT STRING_AGG(COALESCE(a.key, b.key), ', ' ORDER BY COALESCE(a.key, b.key)) INTO wrong
    FROM JSONB_EACH_TEXT(CURRENT_SETTING('test.live')::JSONB) AS a
    FULL JOIN JSONB_EACH_TEXT(CURRENT_SETTING('test.new')::JSONB) AS b ON a.key = b.key
    WHERE a.value IS DISTINCT FROM b.value;
    IF wrong IS NOT NULL THEN
        RAISE EXCEPTION 'FAIL: not the same results in: %', wrong;
    END IF;
END $$;

SELECT 'PASS: same results (' || COUNT(*) || ' columns compared)' AS result FROM JSONB_OBJECT_KEYS(:'live_results'::JSONB);

ROLLBACK;
