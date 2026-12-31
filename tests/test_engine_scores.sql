-- Test: performance score, new centre backs, salary of a poached player.
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_engine_scores.sql

BEGIN;

DO $$
DECLARE
    loc_multiverse BIGINT := (SELECT MIN(id) FROM multiverses);
    id_buyer BIGINT;
    id_seller BIGINT;
    id_player_test BIGINT;
    loc_affinity REAL;
    expected INTEGER;
    got RECORD;
BEGIN
    SELECT MIN(id), MAX(id) INTO id_buyer, id_seller
    FROM clubs WHERE username IS NULL AND id_multiverse = loc_multiverse;
    SELECT MIN(id) INTO id_player_test FROM players
    WHERE id_club = id_seller AND username IS NULL AND date_retire IS NULL AND id_game_currently_playing IS NULL;

    ------ Performance score: a pure striker. With the stats in the right order,
    ------ his best position is striker: (0.1 + 0.05 + 0.05 + 0.3 + 0.1) * 80 * coefficient
    UPDATE players SET keeper = 0, defense = 0, passes = 0, playmaking = 0, winger = 0, scoring = 80, freekick = 0,
        motivation = 60, form = 60, experience = 30, stamina = 50
    WHERE id = id_player_test;
    SELECT performance_score_real AS score, (SELECT MAX(total) FROM (
        SELECT (SELECT SUM(w) FROM unnest(players_calculate_player_weight(ARRAY[0, 0, 0, 0, 0, 80, 0, 60, 60, 30, 100, 50]::real[], pos)) AS w) AS total
        FROM generate_series(1, 14) AS pos) AS positions) AS best
    INTO got FROM players WHERE id = id_player_test;
    IF ABS(got.score - got.best) > 0.01 OR got.score < 30 THEN
        RAISE EXCEPTION 'FAIL: score of a striker: %', got;
    END IF;

    ------ Free kicks are not used by any position
    UPDATE players SET scoring = 0, freekick = 80 WHERE id = id_player_test;
    SELECT performance_score_real AS score INTO got FROM players WHERE id = id_player_test;
    IF got.score <> 0 THEN
        RAISE EXCEPTION 'FAIL: free kicks count in the score: %', got;
    END IF;

    ------ 40 new centre backs of 30 years old: 60 + (0 to 10) in playmaking
    FOR i IN 1..40 LOOP
        id_player_test := players_create_player(
            inp_id_multiverse := loc_multiverse, inp_id_club := id_buyer,
            inp_id_country := (SELECT id_country FROM clubs WHERE id = id_buyer),
            inp_age := 30, inp_shirt_number := 4);
        SELECT playmaking INTO got FROM players WHERE id = id_player_test;
        IF got.playmaking NOT BETWEEN 60 AND 70 THEN
            RAISE EXCEPTION 'FAIL: centre back created with % in playmaking', got.playmaking;
        END IF;
    END LOOP;

    ------ Salary after a transfer: +25%, minus the affinity (0 to 100)
    FOREACH loc_affinity IN ARRAY ARRAY[0, 40, 300, -5] LOOP
        expected := 1000 * (125 - LEAST(GREATEST(loc_affinity, 0), 100)) / 100;
        SELECT MIN(id) INTO id_player_test FROM players
        WHERE id_club = id_seller AND username IS NULL AND date_retire IS NULL AND id_game_currently_playing IS NULL;

        DELETE FROM transfers_bids WHERE id_player = id_player_test;
        DELETE FROM players_poaching WHERE id_player = id_player_test;
        INSERT INTO players_poaching (id_club, id_player, investment_target, affinity)
        VALUES (id_buyer, id_player_test, 500, loc_affinity);
        UPDATE players SET date_bid_end = NOW() + INTERVAL '1 day', transfer_price = 100, expenses_expected = 1000
        WHERE id = id_player_test;
        UPDATE clubs SET cash = 50000 WHERE id = id_buyer;
        PERFORM transfers_handle_new_bid(id_player_test, id_buyer, 1000);
        UPDATE players SET date_bid_end = NOW() - INTERVAL '1 minute' WHERE id = id_player_test;
        PERFORM transfers_handle_transfers(ARRAY[loc_multiverse]);

        SELECT p.id_club, p.expenses_expected, o.affinity, o.investment_target INTO got
        FROM players p JOIN players_poaching o ON o.id_player = p.id AND o.id_club = id_buyer
        WHERE p.id = id_player_test;
        IF got.id_club IS DISTINCT FROM id_buyer OR got.expenses_expected <> expected
        OR got.affinity <> 0 OR got.investment_target <> 0 THEN
            RAISE EXCEPTION 'FAIL: affinity %, expected a salary of %: %', loc_affinity, expected, got;
        END IF;
    END LOOP;
END $$;

SELECT 'PASS: engine scores' AS result;

ROLLBACK;
