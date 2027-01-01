-- Test: a line-up with an empty slot, or with 12 players, is repaired and saved
-- before the game. After a sale, the line-ups left empty stay empty.
-- Changes nothing: everything is rolled back. Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_line_up_repair.sql

BEGIN;

-- Same order as the engine, to never block each other
LOCK TABLE multiverses IN SHARE ROW EXCLUSIVE MODE;

CREATE FUNCTION pg_temp.starters(id_line_up BIGINT) RETURNS BIGINT LANGUAGE sql AS
$$ SELECT COUNT(id) FROM UNNEST((teamcomp_fetch_players_id(id_line_up))[1:14]) AS id $$;

DO $$
DECLARE
    loc_multiverse BIGINT := (SELECT MIN(id) FROM multiverses);
    id_seller BIGINT;
    id_buyer BIGINT;
    id_default BIGINT;
    id_next BIGINT; -- Line-up of a game to come, left empty
    id_keeper BIGINT;
    id_extra BIGINT;
    last_mail BIGINT;
    mails_sent BIGINT;
BEGIN
    SELECT MIN(id), MAX(id) INTO id_seller, id_buyer
    FROM clubs WHERE username IS NULL AND id_multiverse = loc_multiverse;
    SELECT id INTO id_default FROM games_teamcomp
    WHERE id_club = id_seller AND season_number = 0 AND week_number = 1;
    SELECT MAX(id) INTO id_next FROM games_teamcomp
    WHERE id_club = id_seller AND season_number > 0 AND NOT is_played;
    PERFORM teamcomp_copy_previous(id_next, -999); -- Empties it
    PERFORM teamcomp_check_or_correct_errors(id_default, TRUE);
    IF pg_temp.starters(id_default) <> 11 OR pg_temp.starters(id_next) <> 0 THEN
        RAISE EXCEPTION 'FAIL: the test could not start';
    END IF;

    ---- A complete default line-up is copied, without a mail
    SELECT COALESCE(MAX(id), 0) INTO last_mail FROM mails;
    IF teamcomp_check_and_try_populate_if_error(id_next) IS NOT TRUE OR pg_temp.starters(id_next) <> 11
    OR EXISTS (SELECT 1 FROM mails WHERE id > last_mail AND id_club_to = id_seller) THEN
        RAISE EXCEPTION 'FAIL: the default line-up is not just copied';
    END IF;
    PERFORM teamcomp_copy_previous(id_next, -999);

    ---- The goalkeeper is sold: replaced in the default line-up, and the empty one stays empty
    SELECT idgoalkeeper INTO id_keeper FROM games_teamcomp WHERE id = id_default;
    UPDATE clubs SET cash = 50000 WHERE id = id_buyer;
    DELETE FROM transfers_bids WHERE id_player = id_keeper;
    UPDATE players SET date_bid_end = NOW() + INTERVAL '1 day', transfer_price = 100, transfer_status = NULL WHERE id = id_keeper;
    PERFORM transfers_handle_new_bid(id_keeper, id_buyer, 1000);
    UPDATE players SET date_bid_end = NOW() - INTERVAL '1 minute' WHERE id = id_keeper;
    PERFORM transfers_handle_transfers(ARRAY[loc_multiverse]);
    IF (SELECT id_club FROM players WHERE id = id_keeper) IS DISTINCT FROM id_buyer THEN
        RAISE EXCEPTION 'FAIL: the goalkeeper is not sold';
    END IF;
    IF pg_temp.starters(id_default) <> 11 OR id_keeper = ANY(teamcomp_fetch_players_id(id_default)) THEN
        RAISE EXCEPTION 'FAIL: the goalkeeper sold is not replaced in the default line-up';
    END IF;
    IF pg_temp.starters(id_next) <> 0 THEN
        RAISE EXCEPTION 'FAIL: a sale filled a line-up left empty';
    END IF;

    ---- The new goalkeeper leaves an empty slot, as when a player retires
    UPDATE games_teamcomp SET idgoalkeeper = NULL WHERE id = id_default;
    SELECT COALESCE(MAX(id), 0) INTO last_mail FROM mails;
    IF teamcomp_check_and_try_populate_if_error(id_next) IS NOT TRUE OR pg_temp.starters(id_next) <> 11 THEN
        RAISE EXCEPTION 'FAIL: empty slot, the game starts with % players', pg_temp.starters(id_next);
    END IF;
    SELECT COUNT(*) INTO mails_sent FROM mails
    WHERE id > last_mail AND id_club_to = id_seller AND message LIKE '%{idTeamcomp:' || id_next || ',%';
    IF mails_sent <> 1 THEN
        RAISE EXCEPTION 'FAIL: empty slot, % mails instead of 1', mails_sent;
    END IF;

    ---- 12 players: the extra one is taken out
    SELECT id INTO id_extra FROM players WHERE id_club = id_seller AND date_retire IS NULL
    AND NOT id = ANY(ARRAY_REMOVE(teamcomp_fetch_players_id(id_next), NULL)) LIMIT 1;
    IF id_extra IS NULL THEN
        UPDATE games_teamcomp SET idsub1 = NULL WHERE id = id_next;
        SELECT id INTO id_extra FROM players WHERE id_club = id_seller AND date_retire IS NULL
        AND NOT id = ANY(ARRAY_REMOVE(teamcomp_fetch_players_id(id_next), NULL)) LIMIT 1;
    END IF;
    UPDATE games_teamcomp SET idcentralstriker = id_extra WHERE id = id_next;
    IF pg_temp.starters(id_next) <> 12 THEN
        RAISE EXCEPTION 'FAIL: the test could not add a 12th player';
    END IF;
    IF teamcomp_check_or_correct_errors(id_next, TRUE, TRUE) IS NOT TRUE OR pg_temp.starters(id_next) <> 11 THEN
        RAISE EXCEPTION 'FAIL: 12 players, the game starts with %', pg_temp.starters(id_next);
    END IF;

    ---- Not enough players in the club: still refused
    UPDATE players SET id_club = NULL WHERE id_club = id_seller
    AND id NOT IN (SELECT id FROM players WHERE id_club = id_seller AND date_retire IS NULL ORDER BY id LIMIT 8);
    IF teamcomp_check_and_try_populate_if_error(id_next) IS NOT FALSE THEN
        RAISE EXCEPTION 'FAIL: a club with 8 players can play';
    END IF;
END $$;

SELECT 'PASS: line-up repair' AS result;

ROLLBACK;
