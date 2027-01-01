-- Test: in the international cups, each club plays once a week, even when
-- clubs have the same points.
-- Changes nothing: everything is rolled back. Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_cup_schedule.sql

BEGIN;

-- Same order as the engine, to never block each other
LOCK TABLE multiverses IN SHARE ROW EXCLUSIVE MODE;

DO $$
DECLARE
    loc_multiverse BIGINT := (SELECT MIN(id) FROM multiverses);
    season BIGINT; -- A season to come: its cups have no clubs yet
    game RECORD;
    wrong TEXT;
BEGIN
    SELECT MAX(season_number) INTO season FROM games WHERE id_multiverse = loc_multiverse;
    CREATE TEMP TABLE cup_games AS
        SELECT games.id, games.week_number, games.id_league FROM games JOIN leagues ON leagues.id = games.id_league
        WHERE games.id_multiverse = loc_multiverse AND leagues.level = 0 AND games.season_number = season;
    IF (SELECT COUNT(*) FROM cup_games) <> 54 OR EXISTS (
        SELECT 1 FROM games WHERE id IN (SELECT id FROM cup_games) AND (id_club_left IS NOT NULL OR id_club_right IS NOT NULL)) THEN
        RAISE EXCEPTION 'FAIL: the test could not start';
    END IF;

    ---- All the clubs have the same points
    UPDATE clubs SET league_points = 15
    WHERE id_league IN (SELECT id FROM leagues WHERE level = 1 AND id_multiverse = loc_multiverse);

    FOR game IN SELECT * FROM games WHERE id IN (SELECT id FROM cup_games WHERE week_number < 14) ORDER BY id LOOP
        PERFORM main_populate_game(game);
    END LOOP;

    ---- All the games are draws, then the final games are set
    UPDATE games SET score_left = 0, score_right = 0 WHERE id IN (SELECT id FROM cup_games WHERE week_number < 14);
    UPDATE leagues SET is_finished = TRUE WHERE id IN (SELECT id_league FROM cup_games);
    FOR game IN SELECT * FROM games WHERE id IN (SELECT id FROM cup_games WHERE week_number = 14) ORDER BY id LOOP
        PERFORM main_populate_game(game);
    END LOOP;

    ---- In all the cups, each club has one place a week
    SELECT STRING_AGG(FORMAT('week %s: %s places for %s clubs', week_number, places, clubs), ', ') INTO wrong FROM (
        SELECT week_number, COUNT(*) AS places, COUNT(DISTINCT id_club) AS clubs
        FROM games CROSS JOIN LATERAL (VALUES (id_club_left), (id_club_right)) AS sides(id_club)
        WHERE games.id IN (SELECT id FROM cup_games)
        GROUP BY week_number
    ) AS weeks WHERE places <> clubs;
    IF wrong IS NOT NULL THEN
        RAISE EXCEPTION 'FAIL: clubs play twice the same week (%)', wrong;
    END IF;
END $$;

SELECT 'PASS: cup schedule' AS result;

ROLLBACK;
