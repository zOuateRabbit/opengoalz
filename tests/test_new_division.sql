-- Test: when all the clubs of the lowest division of a continent are taken, a new
-- division opens and catches up on its games.
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_new_division.sql

BEGIN;

-- Puts the first multiverse in the given week, with no free club left in Europe
CREATE FUNCTION pg_temp.prepare(inp_week INT) RETURNS SETOF multiverses LANGUAGE plpgsql AS $$
DECLARE
    loc_multiverse BIGINT := (SELECT MIN(id) FROM multiverses);
BEGIN
    UPDATE multiverses SET
        week_number = inp_week,
        date_season_start = NOW() - INTERVAL '7 days' / speed * (inp_week - 0.5),
        date_season_end = NOW() + INTERVAL '7 days' / speed * (14.5 - inp_week)
    WHERE id = loc_multiverse;
    SET LOCAL session_replication_role = replica;
    UPDATE clubs SET username = (SELECT MIN(username) FROM profiles)
    WHERE id_multiverse = loc_multiverse AND continent = 'Europe'
    AND id_league IN (SELECT id FROM leagues WHERE level = 2);
    SET LOCAL session_replication_role = origin;
    RETURN QUERY SELECT * FROM multiverses WHERE id = loc_multiverse;
END $$;

-- The new leagues are the ones of level 3
CREATE FUNCTION pg_temp.check_new_clubs(step TEXT) RETURNS VOID LANGUAGE plpgsql AS $$
DECLARE
    got RECORD;
BEGIN
    SELECT COUNT(DISTINCT l.id) AS leagues, COUNT(c.id) AS clubs, COUNT(c.id) FILTER (WHERE l.continent <> 'Europe') AS elsewhere,
        COUNT(c.id) FILTER (WHERE (SELECT COUNT(*) FROM players p WHERE p.id_club = c.id AND p.date_retire IS NULL) <> 17) AS wrong_squads,
        COUNT(*) FILTER (WHERE (SELECT COUNT(DISTINCT x.pos_league) FROM clubs x WHERE x.id_league = l.id AND x.pos_league BETWEEN 1 AND 6) <> 6) AS wrong_positions
    INTO got FROM leagues l JOIN clubs c ON c.id_league = l.id
    WHERE l.id_multiverse = (SELECT MIN(id) FROM multiverses) AND l.level = 3;
    IF got.leagues <> 4 OR got.clubs <> 24 OR got.elsewhere <> 0 OR got.wrong_squads <> 0 OR got.wrong_positions <> 0 THEN
        RAISE EXCEPTION 'FAIL: % - new clubs: %', step, got;
    END IF;
END $$;

SAVEPOINT start_of_test;

------ Middle of the season: week 5, 4 games to catch up
DO $$
DECLARE
    m RECORD;
    got RECORD;
    old_clubs JSONB;
BEGIN
    SELECT * INTO m FROM pg_temp.prepare(5);
    SELECT jsonb_object_agg(id, cash) INTO old_clubs FROM clubs WHERE id_multiverse = m.id;

    PERFORM leagues_open_new_divisions(m);
    PERFORM leagues_open_new_divisions(m); -- Nothing more the second time
    PERFORM main_simulate_week_games(m) FROM generate_series(1, 3); -- 6 late games per league each time
    PERFORM pg_temp.check_new_clubs('week 5');

    SELECT COUNT(*) FILTER (WHERE date_end IS NOT NULL) AS played, COUNT(*) FILTER (WHERE date_end IS NOT NULL AND week_number > 4) AS too_early,
        COUNT(*) FILTER (WHERE id_club_left IS NULL OR id_club_right IS NULL) AS without_club,
        COUNT(*) AS games, COUNT(*) FILTER (WHERE is_playing) AS still_playing
    INTO got FROM games WHERE games.season_number = m.season_number AND week_number <= 10 AND id_league IN (SELECT id FROM leagues WHERE level = 3 AND id_multiverse = m.id);
    IF got.games <> 120 OR got.played <> 48 OR got.too_early <> 0 OR got.without_club <> 0 OR got.still_playing <> 0 THEN
        RAISE EXCEPTION 'FAIL: week 5 - games: %', got;
    END IF;

    ---- 48 games: 2 or 3 points each
    SELECT SUM(league_points) AS points, (SELECT MIN(energy) FROM players p JOIN clubs c ON c.id = p.id_club JOIN leagues l ON l.id = c.id_league WHERE l.level = 3 AND l.id_multiverse = m.id) AS energy
    INTO got FROM clubs WHERE id_league IN (SELECT id FROM leagues WHERE level = 3 AND id_multiverse = m.id);
    IF got.points NOT BETWEEN 96 AND 144 OR got.energy < 40 THEN
        RAISE EXCEPTION 'FAIL: week 5 - points and energy: %', got;
    END IF;

    ---- The other clubs have not been paid again, and the time has not changed
    IF (SELECT jsonb_object_agg(id, cash) FROM clubs WHERE id_multiverse = m.id AND id::text IN (SELECT jsonb_object_keys(old_clubs))) <> old_clubs
    OR (SELECT (week_number, season_number) FROM multiverses WHERE id = m.id) IS DISTINCT FROM (m.week_number, m.season_number) THEN
        RAISE EXCEPTION 'FAIL: week 5 - the rest of the world has changed';
    END IF;

    ---- Promotion games under the level 2, this season and the next one
    IF (SELECT COUNT(*) FROM games JOIN leagues up ON up.id = games.id_league
        WHERE games.id_multiverse = m.id AND games.season_number IN (m.season_number, m.season_number + 1)
        AND up.level = 2 AND up.continent = 'Europe' AND id_games_description IN (212, 214, 332)) <> 12 THEN
        RAISE EXCEPTION 'FAIL: week 5 - promotion games';
    END IF;
    IF EXISTS (SELECT 1 FROM games WHERE id_multiverse = m.id AND season_number >= m.season_number AND id_games_description BETWEEN 431 AND 443
        AND id_league_club_left IN (SELECT id FROM leagues WHERE level = 2 AND continent = 'Europe')) THEN
        RAISE EXCEPTION 'FAIL: week 5 - the level 2 still has its friendly games of weeks 13 and 14';
    END IF;

    ---- End of the championship: the promotion games find their clubs
    UPDATE multiverses SET week_number = 10 WHERE id = m.id RETURNING * INTO m;
    PERFORM main_handle_season(m);
    IF (SELECT COUNT(*) FROM games JOIN leagues up ON up.id = games.id_league WHERE games.id_multiverse = m.id AND games.season_number = m.season_number
        AND up.level = 2 AND up.continent = 'Europe' AND id_games_description IN (211, 212, 311, 312) AND id_club_left IS NOT NULL AND id_club_right IS NOT NULL) <> 8 THEN
        RAISE EXCEPTION 'FAIL: week 10 - the promotion games of the new division have no clubs';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM clubs_history JOIN clubs ON clubs.id = clubs_history.id_club WHERE clubs.id_multiverse = m.id AND description LIKE '%: Finished % of {Continent:0,%}')
        OR EXISTS (SELECT 1 FROM clubs_history JOIN clubs ON clubs.id = clubs_history.id_club WHERE clubs.id_multiverse = m.id AND description LIKE '%NOT FOUND%') THEN
        RAISE EXCEPTION 'FAIL: week 10 - the history of the clubs does not say the continent';
    END IF;
END $$;

ROLLBACK TO SAVEPOINT start_of_test;

------ After the championship: week 13, promotions next season
DO $$
DECLARE
    m RECORD;
    got RECORD;
    id_last_club BIGINT;
BEGIN
    SELECT * INTO m FROM pg_temp.prepare(13);

    ---- One club is still free: a user takes it, without an error
    SELECT MIN(clubs.id) INTO id_last_club FROM clubs JOIN leagues ON leagues.id = clubs.id_league
    WHERE leagues.level = 2 AND clubs.continent = 'Europe' AND clubs.id_multiverse = m.id;
    SET LOCAL session_replication_role = replica;
    UPDATE clubs SET username = NULL WHERE id = id_last_club;
    SET LOCAL session_replication_role = origin;
    PERFORM leagues_open_new_divisions(m);
    IF EXISTS (SELECT 1 FROM leagues WHERE id_multiverse = m.id AND level = 3) THEN
        RAISE EXCEPTION 'FAIL: a division has opened, but a club was still free';
    END IF;
    UPDATE profiles SET credits_available = 5000 WHERE username = (SELECT MIN(username) FROM profiles);
    UPDATE clubs SET username = (SELECT MIN(username) FROM profiles) WHERE id = id_last_club;

    PERFORM leagues_open_new_divisions(m);
    DELETE FROM games WHERE week_number <= 8 AND season_number = m.season_number -- Only 2 weeks to play: quicker
    AND id_league IN (SELECT id FROM leagues WHERE level = 3 AND id_multiverse = m.id);
    PERFORM main_simulate_week_games(m);
    PERFORM pg_temp.check_new_clubs('week 13');

    SELECT COUNT(*) FILTER (WHERE g.date_end IS NOT NULL) AS played, COUNT(*) AS games,
        (SELECT COUNT(*) FROM games JOIN leagues up ON up.id = games.id_league WHERE games.id_multiverse = m.id AND up.level = 2 AND games.season_number = m.season_number AND id_games_description = 211) AS promotions
    INTO got FROM games g JOIN leagues l ON l.id = g.id_league WHERE l.id_multiverse = m.id AND l.level = 3 AND g.season_number = m.season_number;
    IF got.played <> 24 OR got.games <> 24 OR got.promotions <> 0 THEN
        RAISE EXCEPTION 'FAIL: week 13 - games: %', got;
    END IF;

    ---- Next season: every club has a place, and its games
    UPDATE multiverses SET week_number = 14 WHERE id = m.id RETURNING * INTO m;
    PERFORM main_handle_season(m);
    PERFORM pg_temp.check_new_clubs('next season');
    SELECT COUNT(*) AS games, COUNT(*) FILTER (WHERE id_club_left IS NULL OR id_club_right IS NULL) AS without_club,
        (SELECT COUNT(*) FROM games JOIN leagues up ON up.id = games.id_league WHERE games.id_multiverse = m.id AND up.level = 2 AND games.season_number = m.season_number + 1 AND id_games_description = 211) AS promotions,
        (SELECT COUNT(*) FROM games JOIN leagues l ON l.id = games.id_league WHERE l.id_multiverse = m.id AND l.level = 3 AND games.season_number = m.season_number + 2) AS games_after
    INTO got FROM games g JOIN leagues l ON l.id = g.id_league WHERE l.id_multiverse = m.id AND l.level = 3 AND g.season_number = m.season_number + 1 AND g.week_number <= 10;
    IF got.games <> 120 OR got.without_club <> 0 OR got.promotions <> 2 OR got.games_after < 120 THEN
        RAISE EXCEPTION 'FAIL: next season - games: %', got;
    END IF;
END $$;

SELECT 'PASS: new division' AS result;

ROLLBACK;
