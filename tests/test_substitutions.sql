-- Test: substitutions, ordered by the managers or made by the clubs without one.
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_substitutions.sql

BEGIN;

-- Plays one minute of orders for the line-up, and returns the players at the 21 slots
CREATE FUNCTION pg_temp.play(inp_game games, inp_teamcomp BIGINT, inp_slots INT[], inp_period INT, inp_minute INT, inp_score INT)
RETURNS INT[] LANGUAGE sql AS $$
    SELECT simulate_game_handle_orders(inp_game.id, inp_game.id_club_right, inp_teamcomp,
        teamcomp_fetch_players_id(inp_teamcomp), inp_slots, inp_period, inp_minute, NOW()::timestamp, inp_score);
$$;

DO $$
DECLARE
    all_slots CONSTANT INT[] := ARRAY(SELECT generate_series(1, 21));
    loc_games games[];
    loc_game games;
    teamcomp_left BIGINT;
    teamcomp_right BIGINT;
    ids BIGINT[]; -- The 21 players of the right club
    pitch INT[]; -- The slots of the 11 starters
    slots INT[];
    test RECORD;
    got RECORD;
BEGIN
    ------ Two games of the coming weeks, between clubs without a manager
    SELECT array_agg(g) INTO loc_games FROM (
        SELECT games.* FROM games
        JOIN clubs cl ON cl.id = games.id_club_left AND cl.username IS NULL
        JOIN clubs cr ON cr.id = games.id_club_right AND cr.username IS NULL
        WHERE games.date_end IS NULL AND games.id_multiverse = (SELECT MIN(id) FROM multiverses)
        ORDER BY games.date_start, games.id LIMIT 2) AS g;
    IF COALESCE(array_length(loc_games, 1), 0) < 2 THEN
        RAISE EXCEPTION 'FAIL: this test needs two games to play';
    END IF;

    loc_game := loc_games[1];
    SELECT id INTO teamcomp_left FROM games_teamcomp
    WHERE id_club = loc_game.id_club_left AND season_number = loc_game.season_number AND week_number = loc_game.week_number;
    SELECT id INTO teamcomp_right FROM games_teamcomp
    WHERE id_club = loc_game.id_club_right AND season_number = loc_game.season_number AND week_number = loc_game.week_number;
    IF NOT teamcomp_check_and_try_populate_if_error(teamcomp_left)
    OR NOT teamcomp_check_and_try_populate_if_error(teamcomp_right) THEN
        RAISE EXCEPTION 'FAIL: no valid line-up for the test';
    END IF;
    ids := teamcomp_fetch_players_id(teamcomp_right);
    pitch := ARRAY(SELECT slot FROM generate_series(1, 14) AS slot WHERE ids[slot] IS NOT NULL ORDER BY slot);
    IF ids[20] IS NULL THEN
        RAISE EXCEPTION 'FAIL: this test needs 6 players on the bench';
    END IF;

    ------ When is an order played?
    FOR test IN SELECT * FROM (VALUES
        -- minute, condition, period, minute of the game, goal difference, played?
        (60, NULL, 2, 59, 0, FALSE), (60, NULL, 2, 60, 0, TRUE), (60, NULL, 2, 75, -3, TRUE),
        (46, NULL, 1, 47, 0, FALSE), (46, NULL, 2, 46, 0, TRUE), -- 45+2 is before the 46th minute
        (91, NULL, 2, 94, 0, FALSE), (91, NULL, 3, 91, 0, TRUE),
        (60, 1, 2, 60, 0, FALSE), (60, 1, 2, 60, 1, TRUE), (60, 1, 2, 60, 3, TRUE), (60, 2, 2, 60, 1, FALSE),
        (60, -1, 2, 60, 0, FALSE), (60, -1, 2, 60, -1, TRUE), (60, -1, 2, 60, -3, TRUE), (60, -1, 2, 60, 2, FALSE),
        (60, 0, 2, 60, 0, TRUE), (60, 0, 2, 60, 1, FALSE), (60, 0, 2, 60, -1, FALSE),
        (NULL, -2, 1, 10, -2, TRUE), (NULL, -2, 1, 10, -1, FALSE)
    ) AS t(order_minute, order_condition, period, minute, score, is_played) LOOP
        DELETE FROM game_orders WHERE id_teamcomp = teamcomp_right;
        INSERT INTO game_orders (id_teamcomp, id_player_out, id_player_in, minute, condition)
        VALUES (teamcomp_right, ids[pitch[11]], ids[16], test.order_minute, test.order_condition);
        slots := pg_temp.play(loc_game, teamcomp_right, all_slots, test.period, test.minute, test.score);
        SELECT minute_real, error INTO got FROM game_orders WHERE id_teamcomp = teamcomp_right;
        IF got.error IS NOT NULL OR (got.minute_real IS NOT DISTINCT FROM test.minute) <> test.is_played
        OR (slots[pitch[11]] = 16) <> test.is_played OR (slots[16] IS NULL) <> test.is_played THEN
            RAISE EXCEPTION 'FAIL: order % gave % %', test, got, slots;
        END IF;
    END LOOP;

    ------ Orders that are not possible, and the limit of 5
    DELETE FROM game_events WHERE id_game = loc_game.id;
    DELETE FROM game_orders WHERE id_teamcomp = teamcomp_right;
    INSERT INTO game_orders (id_teamcomp, id_player_out, id_player_in, minute) VALUES
        (teamcomp_right, ids[pitch[2]], ids[15], 10),
        (teamcomp_right, ids[pitch[2]], ids[16], 11), -- Already off
        (teamcomp_right, ids[pitch[3]], ids[15], 12), -- Already on
        (teamcomp_right, ids[pitch[3]], ids[pitch[2]], 13), -- Can't come back
        (teamcomp_right, ids[pitch[3]], ids[pitch[4]], 14), -- Already playing
        (teamcomp_right, ids[pitch[3]], (teamcomp_fetch_players_id(teamcomp_left))[pitch[1]], 15), -- Not in the club
        (teamcomp_right, ids[15], ids[16], 20), -- A substitute may be replaced
        (teamcomp_right, ids[pitch[4]], ids[17], 21),
        (teamcomp_right, ids[pitch[5]], ids[18], 22),
        (teamcomp_right, ids[pitch[6]], ids[19], 23),
        (teamcomp_right, ids[pitch[7]], ids[20], 24); -- The sixth
    slots := pg_temp.play(loc_game, teamcomp_right, all_slots, 1, 30, 0);
    SELECT string_agg(CASE
        WHEN error IS NULL THEN 'ok' WHEN error LIKE '%not on the pitch' THEN 'pitch'
        WHEN error LIKE '%not on the bench' THEN 'bench' WHEN error LIKE 'The 5 %' THEN 'limit' END, ',' ORDER BY id) AS results
    INTO got FROM game_orders WHERE id_teamcomp = teamcomp_right;
    IF got.results IS DISTINCT FROM 'ok,pitch,bench,bench,bench,bench,ok,ok,ok,ok,limit' OR slots[pitch[2]] <> 16 THEN
        RAISE EXCEPTION 'FAIL: impossible orders: % %', got, slots;
    END IF;
    SELECT COUNT(*) FILTER (WHERE event_type = 'substitution') AS subs, COUNT(*) FILTER (WHERE event_type = 'order error') AS errors,
        bool_and(id_club = loc_game.id_club_right AND id_event_type IS NOT NULL) AS is_ok
    INTO got FROM game_events WHERE id_game = loc_game.id;
    IF got IS DISTINCT FROM ROW(5::BIGINT, 6::BIGINT, TRUE) THEN
        RAISE EXCEPTION 'FAIL: events of the orders: %', got;
    END IF;
    ------ An order is only handled once
    PERFORM pg_temp.play(loc_game, teamcomp_right, slots, 1, 31, 0);
    IF (SELECT COUNT(*) FROM game_events WHERE id_game = loc_game.id) <> 11 THEN
        RAISE EXCEPTION 'FAIL: orders handled twice';
    END IF;

    ------ A whole game. Right club: a manager who replaces 5 players early. Left club: none
    DELETE FROM game_events WHERE id_game = loc_game.id;
    DELETE FROM game_orders WHERE id_teamcomp = teamcomp_right;
    SET LOCAL session_replication_role = replica;
    UPDATE clubs SET username = (SELECT MIN(username) FROM profiles) WHERE id = loc_game.id_club_right;
    SET LOCAL session_replication_role = origin;
    INSERT INTO game_orders (id_teamcomp, id_player_out, id_player_in, minute)
    SELECT teamcomp_right, ids[pitch[12 - n]], ids[14 + n], 5 + n FROM generate_series(1, 5) AS n;
    ------ The club without a manager: tired starters, a rested bench
    UPDATE players SET energy = 60 WHERE id = ANY((teamcomp_fetch_players_id(teamcomp_left))[1:14]);
    UPDATE players SET energy = 100 WHERE id = ANY((teamcomp_fetch_players_id(teamcomp_left))[15:21]);
    PERFORM simulate_game_main(loc_game.id);

    IF (SELECT COUNT(*) FROM game_orders WHERE id_teamcomp = teamcomp_right AND minute_real = minute AND error IS NULL) <> 5 THEN
        RAISE EXCEPTION 'FAIL: the orders of the manager were not played';
    END IF;
    SELECT COUNT(*) AS subs, MIN(game_minute) AS first_minute, MAX(game_minute) AS last_minute,
        bool_or(id_player2 = (teamcomp_fetch_players_id(teamcomp_left))[1]) AS is_keeper
    INTO got FROM game_events
    WHERE id_game = loc_game.id AND id_club = loc_game.id_club_left AND event_type = 'substitution';
    IF got IS DISTINCT FROM ROW(5::BIGINT, 60::SMALLINT, 80::SMALLINT, FALSE) THEN
        RAISE EXCEPTION 'FAIL: substitutions of a club without a manager: %', got;
    END IF;

    ------ Another game, between two clubs without a manager: with the players as they are
    PERFORM simulate_game_main(loc_games[2].id);

    ------ In both games: always 11 players on the pitch, and only they score, pass or defend
    FOR loc_game IN SELECT * FROM games WHERE id IN (loc_games[1].id, loc_games[2].id) LOOP
        IF loc_game.date_end IS NULL OR loc_game.is_left_forfeit OR loc_game.is_right_forfeit THEN
            RAISE EXCEPTION 'FAIL: game not played: %', loc_game;
        END IF;
        SELECT period, minute, is_left_club_player, COUNT(DISTINCT id_player) AS players INTO got
        FROM game_player_stats_all WHERE id_game = loc_game.id
        GROUP BY 1, 2, 3 HAVING COUNT(DISTINCT id_player) <> 11 OR COUNT(*) <> 11 LIMIT 1;
        IF FOUND THEN
            RAISE EXCEPTION 'FAIL: not 11 players on the pitch: %', got;
        END IF;
        SELECT e.* INTO got FROM game_events e
        CROSS JOIN LATERAL unnest(ARRAY[e.id_player, e.id_player2, e.id_player3]) AS p(id)
        WHERE e.id_game = loc_game.id AND e.event_type IN ('goal', 'opportunity') AND p.id IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM game_player_stats_all s
            WHERE s.id_game = e.id_game AND s.id_player = p.id AND s.period = e.game_period AND s.minute = e.game_minute)
        LIMIT 1;
        IF FOUND THEN
            RAISE EXCEPTION 'FAIL: an event with a player who is not on the pitch: %', got;
        END IF;
    END LOOP;
    IF EXISTS (SELECT 1 FROM players WHERE energy > 100 OR energy < 0) THEN
        RAISE EXCEPTION 'FAIL: energy out of 0-100';
    END IF;
END $$;

SELECT 'PASS: substitutions' AS result;

ROLLBACK;
