-- Test: coach and scout (naming, replacing, death), scouting strength, and
-- defenders of the right side.
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_staff.sql

BEGIN;

DO $$
DECLARE
    loc_multiverse BIGINT := (SELECT MIN(id) FROM multiverses);
    id_club_test BIGINT;
    ids BIGINT[];
    got RECORD;
BEGIN
    SELECT MIN(id) INTO id_club_test FROM clubs WHERE username IS NULL AND id_multiverse = loc_multiverse;
    SELECT ARRAY_AGG(id) INTO ids FROM (
        SELECT id FROM players WHERE id_club = id_club_test AND username IS NULL AND date_retire IS NULL
        AND id_game_currently_playing IS NULL ORDER BY id LIMIT 3) AS p;
    UPDATE clubs SET id_coach = NULL, id_scout = NULL WHERE id = id_club_test;
    UPDATE clubs SET cash = 10000 WHERE id = id_club_test;
    DELETE FROM mails WHERE id_club_to = id_club_test;

    ------ A coach and a scout at the same time: both are named and paid
    UPDATE clubs SET id_coach = ids[1], id_scout = ids[2] WHERE id = id_club_test;
    SELECT cash, (SELECT COUNT(*) FROM mails WHERE id_club_to = id_club_test AND message LIKE '%paid 1000%') AS mails,
        (SELECT COUNT(*) FROM players WHERE id = ANY(ids[1:2]) AND is_staff) AS staff
    INTO got FROM clubs WHERE id = id_club_test;
    IF got.cash <> 8000 OR got.mails <> 2 OR got.staff <> 2 THEN
        RAISE EXCEPTION 'FAIL: naming a coach and a scout: %', got;
    END IF;

    ------ Another coach: the former one is no longer in the staff
    UPDATE clubs SET id_coach = ids[3] WHERE id = id_club_test;
    SELECT cash, (SELECT is_staff FROM players WHERE id = ids[1]) AS former, (SELECT is_staff FROM players WHERE id = ids[3]) AS new
    INTO got FROM clubs WHERE id = id_club_test;
    IF got.cash <> 7000 OR got.former OR NOT got.new THEN
        RAISE EXCEPTION 'FAIL: replacing the coach: %', got;
    END IF;

    ------ The coach dies: one mail, nothing to pay
    DELETE FROM mails WHERE id_club_to = id_club_test;
    UPDATE players SET date_death = NOW() WHERE id = ids[3];
    SELECT cash, id_coach, id_scout, (SELECT COUNT(*) FROM mails WHERE id_club_to = id_club_test) AS mails,
        (SELECT COUNT(*) FROM mails WHERE id_club_to = id_club_test AND title = 'Our coach has died' AND message IS NOT NULL) AS mails_death
    INTO got FROM clubs WHERE id = id_club_test;
    IF got.cash <> 7000 OR got.id_coach IS NOT NULL OR got.id_scout <> ids[2] OR got.mails <> 1 OR got.mails_death <> 1 THEN
        RAISE EXCEPTION 'FAIL: death of the coach: %', got;
    END IF;

    UPDATE clubs SET id_coach = ids[1] WHERE id = id_club_test;

    ------ Scouting: the scout counts fully, the coach half
    UPDATE players SET coef_scout = 60 WHERE id = ids[1];
    UPDATE players SET coef_scout = 80 WHERE id = ids[2];
    UPDATE clubs SET cash = 1000000, scouts_weight = 1000, expenses_scouts_target = 1000 WHERE id = id_club_test;
    PERFORM main_handle_clubs(multiverses) FROM multiverses WHERE id = loc_multiverse;
    SELECT scouts_weight INTO got FROM clubs WHERE id = id_club_test;
    IF got.scouts_weight <> 990 + 1000 * (1 + 0.8 + 0.3) THEN
        RAISE EXCEPTION 'FAIL: scouting strength: %', got;
    END IF;

    ------ The right side of the team is the mirror of the left one
    ------ (weights: left, centre, right defense, midfield, left, centre, right attack)
    SELECT * INTO got FROM (
        SELECT l, r, players_calculate_player_weight(stats, l) AS wl, players_calculate_player_weight(stats, r) AS wr
        FROM (VALUES (2, 6), (3, 5), (7, 11), (8, 10), (12, 14)) AS pairs(l, r),
            (SELECT ARRAY[10, 20, 30, 40, 50, 60, 70, 70, 70, 10, 100, 100]::real[] AS stats) AS s) AS w
    WHERE EXISTS (SELECT 1 FROM (VALUES (1, 3), (2, 2), (4, 4), (5, 7), (6, 6), (3, 1), (7, 5)) AS m(a, b)
        WHERE ABS(wl[a] - wr[b]) > 0.01)
    LIMIT 1;
    IF FOUND THEN
        RAISE EXCEPTION 'FAIL: positions not symmetrical: %', got;
    END IF;
END $$;

SELECT 'PASS: staff' AS result;

ROLLBACK;
