-- Test: the number of players of the clubs (clubs.number_players).
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_player_count.sql

BEGIN;

CREATE FUNCTION pg_temp.check_count(step TEXT, inp_id_club BIGINT, expected BIGINT) RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE
    got INTEGER := (SELECT number_players FROM clubs WHERE id = inp_id_club);
BEGIN
    IF got IS DISTINCT FROM expected THEN
        RAISE EXCEPTION 'FAIL: %: % players instead of %', step, got, expected;
    END IF;
END $$;

DO $$
DECLARE
    loc_multiverse BIGINT := (SELECT MIN(id) FROM multiverses);
    club_a BIGINT;
    club_b BIGINT;
    number_a BIGINT;
    number_b BIGINT;
    ids BIGINT[];
BEGIN
    SELECT MIN(id), MAX(id) INTO club_a, club_b
    FROM clubs WHERE username IS NULL AND id_multiverse = loc_multiverse;
    number_a := (SELECT COUNT(*) FROM players WHERE id_club = club_a AND date_retire IS NULL);
    number_b := (SELECT COUNT(*) FROM players WHERE id_club = club_b AND date_retire IS NULL);
    ids := ARRAY(SELECT id FROM players WHERE id_club = club_a AND date_retire IS NULL ORDER BY id LIMIT 4);

    PERFORM pg_temp.check_count('before', club_a, number_a);

    UPDATE players SET id_club = club_b WHERE id = ids[1];
    PERFORM pg_temp.check_count('transfer, old club', club_a, number_a - 1);
    PERFORM pg_temp.check_count('transfer, new club', club_b, number_b + 1);

    UPDATE players SET id_club = NULL WHERE id = ids[2];
    PERFORM pg_temp.check_count('left', club_a, number_a - 2);

    UPDATE players SET date_retire = NOW() WHERE id = ids[3];
    PERFORM pg_temp.check_count('retired at the club', club_a, number_a - 3);
    UPDATE players SET id_club = NULL WHERE id = ids[3];
    PERFORM pg_temp.check_count('retired, then left', club_a, number_a - 3);

    UPDATE players SET date_retire = NOW(), id_club = NULL WHERE id = ids[4];
    PERFORM pg_temp.check_count('retired and left at once', club_a, number_a - 4);

    ids[1] := players_create_player(
        inp_id_multiverse := loc_multiverse, inp_id_club := club_a,
        inp_id_country := (SELECT id_country FROM clubs WHERE id = club_a),
        inp_age := 20, inp_shirt_number := 10);
    PERFORM pg_temp.check_count('new player', club_a, number_a - 3);
END $$;

SELECT 'PASS: player count' AS result;

ROLLBACK;
