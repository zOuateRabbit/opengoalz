-- Test: players retire at their club from 35 years old.
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_retirement.sql

BEGIN;

DO $$
DECLARE
    loc_multiverse BIGINT := (SELECT MIN(id) FROM multiverses);
    loc_username TEXT := (SELECT MIN(username) FROM profiles); -- Any user
    id_bot BIGINT;
    id_managed BIGINT;
    ids BIGINT[];
    id_veteran BIGINT;
    id_embodied BIGINT;
    size_before INT;
    birth_old TIMESTAMPTZ;
    birth_34 TIMESTAMPTZ;
    got RECORD;
BEGIN
    ------ Everybody is 34, and then some are 140: 100% chance to retire
    SELECT date_handling - INTERVAL '14 weeks' * 34.5 / speed, date_handling - INTERVAL '14 weeks' * 140 / speed
    INTO birth_34, birth_old FROM multiverses WHERE id = loc_multiverse;
    UPDATE players SET date_birth = birth_34 WHERE id_multiverse = loc_multiverse AND id_club IS NOT NULL;

    SELECT MIN(id), MAX(id) INTO id_bot, id_managed FROM clubs WHERE username IS NULL AND id_multiverse = loc_multiverse;
    PERFORM players_handle_retirement(multiverses) FROM multiverses WHERE id = loc_multiverse;
    IF EXISTS (SELECT 1 FROM players WHERE id_multiverse = loc_multiverse AND id_club IS NOT NULL
        AND date_retire = (SELECT date_handling FROM multiverses WHERE id = loc_multiverse)) THEN
        RAISE EXCEPTION 'FAIL: a player of 34 has retired';
    END IF;

    ------ Club without a manager: coach, then scout, then nothing left
    UPDATE clubs SET id_coach = NULL, id_scout = NULL WHERE id = id_bot;
    UPDATE clubs SET cash = 5000 WHERE id = id_bot;
    SELECT ARRAY_AGG(id) INTO ids FROM (SELECT id FROM players WHERE id_club = id_bot AND username IS NULL
        AND date_retire IS NULL AND date_bid_end IS NULL AND id_game_currently_playing IS NULL ORDER BY id LIMIT 3) AS p;
    SELECT COUNT(*) INTO size_before FROM players WHERE id_club = id_bot AND date_retire IS NULL;
    UPDATE players SET date_birth = birth_old WHERE id = ANY(ids);

    ------ Club with a manager, a veteran and an embodied player
    SET LOCAL session_replication_role = replica;
    UPDATE clubs SET username = loc_username WHERE id = id_managed;
    SET LOCAL session_replication_role = origin;
    SELECT MIN(id), MAX(id) INTO id_veteran, id_embodied FROM players WHERE id_club = id_managed AND username IS NULL
        AND date_retire IS NULL AND date_bid_end IS NULL AND id_game_currently_playing IS NULL;
    SET LOCAL session_replication_role = replica;
    UPDATE players SET username = loc_username, date_birth = birth_old WHERE id = id_embodied;
    SET LOCAL session_replication_role = origin;
    UPDATE players SET date_birth = birth_old WHERE id = id_veteran;
    DELETE FROM mails WHERE id_club_to IN (id_bot, id_managed);

    PERFORM players_handle_retirement(multiverses) FROM multiverses WHERE id = loc_multiverse;

    SELECT c.cash, c.number_players, c.id_coach = ANY(ids) AS coach, c.id_scout = ANY(ids) AS scout, c.id_coach <> c.id_scout AS two,
        (SELECT COUNT(*) FROM players WHERE id = ANY(ids) AND date_retire IS NOT NULL) AS retired,
        (SELECT COUNT(*) FROM players WHERE id = ANY(ids) AND id_club = id_bot) AS stayed,
        (SELECT COUNT(*) FROM players WHERE id_club = id_bot AND date_retire IS NULL) AS squad
    INTO got FROM clubs c WHERE c.id = id_bot;
    IF got.cash <> 3000 OR got.coach IS NOT TRUE OR got.scout IS NOT TRUE OR got.two IS NOT TRUE
    OR got.retired <> 3 OR got.stayed <> 2 OR got.squad <> size_before OR got.number_players <> size_before THEN
        RAISE EXCEPTION 'FAIL: club without a manager (squad of %): %', size_before, got;
    END IF;

    SELECT p.date_retire IS NOT NULL AS retired, p.id_club = id_managed AS stayed, p.is_staff, p.shirt_number,
        (SELECT date_retire FROM players WHERE id = id_embodied) AS embodied_retired,
        (SELECT COUNT(*) FROM mails WHERE id_club_to = id_managed AND title LIKE '%has retired' AND message IS NOT NULL) AS mails,
        (SELECT COUNT(*) FROM games_teamcomp t WHERE t.id_club = id_managed AND NOT t.is_played
            AND to_jsonb(t) - 'id' - 'id_club' - 'id_game' @> jsonb_build_object('idgoalkeeper', id_veteran)) AS lineups
    INTO got FROM players p WHERE p.id = id_veteran;
    IF got.retired IS NOT TRUE OR got.stayed IS NOT TRUE OR got.shirt_number IS NOT NULL
    OR got.embodied_retired IS NOT NULL OR got.mails <> 1 OR got.lineups <> 0 THEN
        RAISE EXCEPTION 'FAIL: club with a manager: %', got;
    END IF;

    ------ The manager can name them
    UPDATE clubs SET id_scout = id_veteran WHERE id = id_managed;
    IF NOT (SELECT is_staff FROM players WHERE id = id_veteran) THEN
        RAISE EXCEPTION 'FAIL: the retired player was not named scout';
    END IF;

    ------ Poor club without a manager: it saves up, then names the retired player scout
    UPDATE clubs SET id_coach = ids[1], id_scout = NULL WHERE id = id_bot;
    UPDATE players SET id_club = id_bot, date_retire = (SELECT date_handling FROM multiverses WHERE id = loc_multiverse), date_bid_end = NULL, is_staff = FALSE WHERE id = ids[2];
    UPDATE players SET expenses_missed = 0, expenses_expected = 100 WHERE id_club = id_bot;
    UPDATE clubs SET cash = 0, expenses_training_target = 1000,
        revenues_sponsors = 600 + 100 * (SELECT COUNT(*) FROM players WHERE id_club = id_bot)
    WHERE id = id_bot;
    UPDATE players SET date_birth = birth_34 WHERE id_club = id_bot;
    FOR week IN 1..2 LOOP
        UPDATE players SET expenses_payed = 0 WHERE id_multiverse = loc_multiverse;
        PERFORM main_handle_clubs(multiverses) FROM multiverses WHERE id = loc_multiverse;
        PERFORM players_handle_retirement(multiverses) FROM multiverses WHERE id = loc_multiverse;
        SELECT cash, id_scout, expenses_training_applied AS training INTO got FROM clubs WHERE id = id_bot;
        IF (week = 1 AND (got.id_scout IS NOT NULL OR got.cash <> 570 OR got.training <> 0))
        OR (week = 2 AND (got.id_scout IS DISTINCT FROM ids[2] OR got.cash NOT BETWEEN 0 AND 10)) THEN
            RAISE EXCEPTION 'FAIL: club that saves up, week %: %', week, got;
        END IF;
    END LOOP;

    ------ Without money, the retired player leaves after a season
    UPDATE clubs SET id_scout = NULL WHERE id = id_bot;
    UPDATE clubs SET cash = 0 WHERE id = id_bot;
    UPDATE players SET date_retire = date_retire - INTERVAL '15 weeks' WHERE id = ids[2];
    PERFORM players_handle_retirement(multiverses) FROM multiverses WHERE id = loc_multiverse;
    IF (SELECT id_club FROM players WHERE id = ids[2]) IS NOT NULL THEN
        RAISE EXCEPTION 'FAIL: the retired player without a job is still there after a season';
    END IF;

    ------ The whole weekly update runs
    PERFORM main_handle_players(multiverses) FROM multiverses WHERE id = loc_multiverse;
END $$;

SELECT 'PASS: retirement' AS result;

ROLLBACK;
