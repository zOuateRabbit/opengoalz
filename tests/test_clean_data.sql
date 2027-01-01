-- Test: the cleanup deletes what is more than 30 seasons old, once per season.
-- Changes nothing: everything is rolled back. Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_clean_data.sql

BEGIN;

CREATE TEMP TABLE m AS SELECT id, season_number AS season FROM multiverses WHERE id = (SELECT MIN(id) FROM multiverses);
UPDATE multiverses SET season_cleaned = NULL WHERE id = (SELECT id FROM m);

-- Three rows of each table: too old, just recent enough, and too old but only
-- after the first cleanup
CREATE TEMP TABLE rows AS
    SELECT 'games' AS name, id, ROW_NUMBER() OVER (ORDER BY id) AS n FROM (
        SELECT id FROM games WHERE id_multiverse = (SELECT id FROM m)
        -- Not a game that another one waits for
        AND NOT EXISTS (SELECT 1 FROM games AS g WHERE games.id IN (g.id_game_club_left, g.id_game_club_right, g.is_return_game_id_game_first_round))
        ORDER BY id LIMIT 3) AS t
    UNION ALL
    SELECT 'players', id, ROW_NUMBER() OVER (ORDER BY id) FROM (
        SELECT s.id FROM players_history_stats AS s JOIN players ON players.id = s.id_player
        WHERE players.id_multiverse = (SELECT id FROM m) LIMIT 3) AS t
    UNION ALL
    SELECT 'clubs', id, ROW_NUMBER() OVER (ORDER BY id) FROM (
        SELECT h.id FROM clubs_history_weekly AS h JOIN clubs ON clubs.id = h.id_club
        WHERE clubs.id_multiverse = (SELECT id FROM m) LIMIT 3) AS t;

-- The rows that are left, as 'clubs2 clubs3 games2...'
CREATE FUNCTION pg_temp.rows_left() RETURNS text LANGUAGE sql AS $$
    SELECT STRING_AGG(name || n, ' ' ORDER BY name, n) FROM rows
    WHERE (name = 'games' AND EXISTS (SELECT 1 FROM games WHERE games.id = rows.id))
    OR (name = 'players' AND EXISTS (SELECT 1 FROM players_history_stats AS s WHERE s.id = rows.id))
    OR (name = 'clubs' AND EXISTS (SELECT 1 FROM clubs_history_weekly AS h WHERE h.id = rows.id));
$$;
CREATE FUNCTION pg_temp.set_season(inp_n bigint, inp_season bigint) RETURNS void LANGUAGE sql AS $$
    UPDATE games SET season_number = inp_season WHERE id IN (SELECT id FROM rows WHERE name = 'games' AND n = inp_n);
    UPDATE players_history_stats SET season_number = inp_season WHERE id IN (SELECT id FROM rows WHERE name = 'players' AND n = inp_n);
    UPDATE clubs_history_weekly SET season_number = inp_season WHERE id IN (SELECT id FROM rows WHERE name = 'clubs' AND n = inp_n);
$$;

DO $$
DECLARE
    season BIGINT := (SELECT m.season FROM m);
    id_mail BIGINT;
    started TIMESTAMPTZ;
BEGIN
    IF pg_temp.rows_left() <> 'clubs1 clubs2 clubs3 games1 games2 games3 players1 players2 players3' THEN
        RAISE EXCEPTION 'Not enough data for this test: %', pg_temp.rows_left();
    END IF;

    ---- First cleanup of the season: only what is older than 30 seasons goes
    PERFORM pg_temp.set_season(1, season - 31), pg_temp.set_season(2, season - 30);
    CALL clean_data();
    IF pg_temp.rows_left() <> 'clubs2 clubs3 games2 games3 players2 players3' THEN
        RAISE EXCEPTION 'FAIL: first cleanup, left: %', pg_temp.rows_left();
    END IF;

    ---- Same season: the old seasons are not read again, but the mails are
    PERFORM pg_temp.set_season(3, season - 31);
    INSERT INTO mails (id_club_to, title, message, date_delete)
    SELECT MIN(id), 'Test', 'Test', NOW() - INTERVAL '1 day' FROM clubs RETURNING id INTO id_mail;
    started := clock_timestamp();
    CALL clean_data();
    RAISE NOTICE 'Cleanup in the same season: % ms', ROUND(EXTRACT(EPOCH FROM clock_timestamp() - started) * 1000);
    IF pg_temp.rows_left() <> 'clubs2 clubs3 games2 games3 players2 players3' THEN
        RAISE EXCEPTION 'FAIL: same season, left: %', pg_temp.rows_left();
    END IF;
    IF EXISTS (SELECT 1 FROM mails WHERE id = id_mail) THEN
        RAISE EXCEPTION 'FAIL: the expired mail is still there';
    END IF;

    ---- New season: cleaned again, and the season before is now too old as well
    UPDATE multiverses SET season_number = season_number + 1 WHERE id = (SELECT id FROM m);
    CALL clean_data();
    IF pg_temp.rows_left() IS NOT NULL THEN
        RAISE EXCEPTION 'FAIL: new season, left: %', pg_temp.rows_left();
    END IF;
END $$;

SELECT 'PASS: cleanup' AS result;

ROLLBACK;
