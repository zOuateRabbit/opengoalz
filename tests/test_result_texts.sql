-- Test: the mails and the history after the barrages and the international
-- cups go to the right clubs, and the texts can be read by the app.
-- Changes nothing: everything is rolled back. Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_result_texts.sql

BEGIN;

-- Same order as the engine, to never block each other
LOCK TABLE multiverses IN SHARE ROW EXCLUSIVE MODE;

DO $$
DECLARE
    game RECORD;
    kind INT;
    last_mail BIGINT;
    last_club_line BIGINT;
    last_player_line BIGINT;
    title_left TEXT;
    title_right TEXT;
    place_left TEXT;
    place_right TEXT;
    places TEXT[];
BEGIN
    -- Any game already played, replayed below as each kind of game
    SELECT id, id_club_left, id_club_right INTO game FROM games
    WHERE is_playing = FALSE AND id_club_left IS NOT NULL AND id_club_right IS NOT NULL
    AND expected_elo_result IS NOT NULL
    ORDER BY id LIMIT 1;

    ---- Barrages: the club on the right wins, and goes up
    FOREACH kind IN ARRAY ARRAY[214, 332] LOOP
        SELECT COALESCE(MAX(id), 0) INTO last_mail FROM mails;
        UPDATE games SET id_games_description = kind, score_left = 0, score_right = 1,
            score_cumul_with_penalty_left = 0, score_cumul_with_penalty_right = 1
        WHERE id = game.id;
        PERFORM simulate_game_set_is_played(game.id);

        SELECT title || message INTO title_left FROM mails WHERE id > last_mail AND id_club_to = game.id_club_left;
        SELECT title || message INTO title_right FROM mails WHERE id > last_mail AND id_club_to = game.id_club_right;
        IF title_left NOT LIKE '%Defeat => We are demoted%relegated%' OR title_left LIKE '%promoted%' THEN
            RAISE EXCEPTION 'FAIL: game %, the club going down got: %', kind, title_left;
        END IF;
        IF title_right NOT LIKE '%Victory => We are promoted%promoted%' OR title_right LIKE '%relegated%' THEN
            RAISE EXCEPTION 'FAIL: game %, the club going up got: %', kind, title_right;
        END IF;
    END LOOP;

    ---- International cups: the club on the left wins
    FOREACH kind IN ARRAY ARRAY[14, 15, 16] LOOP
        places := CASE kind WHEN 14 THEN ARRAY['1st', '2nd'] WHEN 15 THEN ARRAY['3rd', '4th'] ELSE ARRAY['5th', '6th'] END;
        SELECT COALESCE(MAX(id), 0) INTO last_club_line FROM clubs_history;
        SELECT COALESCE(MAX(id), 0) INTO last_player_line FROM players_history;
        UPDATE games SET id_games_description = kind, score_left = 2, score_right = 1,
            score_cumul_with_penalty_left = 2, score_cumul_with_penalty_right = 1
        WHERE id = game.id;
        PERFORM simulate_game_set_is_played(game.id);

        SELECT description INTO place_left FROM clubs_history
        WHERE id > last_club_line AND id_club = game.id_club_left AND is_ranking_description;
        SELECT description INTO place_right FROM clubs_history
        WHERE id > last_club_line AND id_club = game.id_club_right AND is_ranking_description;
        IF place_left IS NULL OR place_left NOT LIKE '%Finished ' || places[1] || ' of {idLeague:%' THEN
            RAISE EXCEPTION 'FAIL: game %, the history of the winner has: %', kind, place_left;
        END IF;
        IF place_right IS NULL OR place_right NOT LIKE '%Finished ' || places[2] || ' of {idLeague:%' THEN
            RAISE EXCEPTION 'FAIL: game %, the history of the loser has: %', kind, place_right;
        END IF;
        IF (SELECT COUNT(*) FROM players_history WHERE id > last_player_line AND is_ranking_description)
            <> (SELECT COUNT(*) FROM players WHERE id_club IN (game.id_club_left, game.id_club_right)) THEN
            RAISE EXCEPTION 'FAIL: game %, each player of both clubs should have one line of history', kind;
        END IF;
    END LOOP;
END $$;

-- The app only reads texts such as {Continent:0,Europe}
DO $$
BEGIN
    IF string_parser(inp_entity_type := 'Continent', inp_text := 'Europe') <> '{Continent:0,Europe}' THEN
        RAISE EXCEPTION 'FAIL: the continent is written %', string_parser(inp_entity_type := 'Continent', inp_text := 'Europe');
    END IF;
    IF EXISTS (SELECT 1 FROM clubs_history JOIN clubs ON clubs.id = clubs_history.id_club
        WHERE clubs.id_multiverse = 1 AND description LIKE '%NOT FOUND%') THEN
        RAISE EXCEPTION 'FAIL: NOT FOUND is still in the history of the clubs';
    END IF;
END $$;

-- A line-up with a retired player is repaired before the game
DO $$
DECLARE
    line_up RECORD;
    last_mail BIGINT;
BEGIN
    SELECT games_teamcomp.id, games_teamcomp.id_club INTO line_up FROM games_teamcomp
    JOIN clubs ON clubs.id = games_teamcomp.id_club
    JOIN multiverses ON multiverses.id = clubs.id_multiverse
    WHERE games_teamcomp.season_number = multiverses.season_number AND NOT games_teamcomp.is_played
    ORDER BY games_teamcomp.id LIMIT 1;
    SELECT COALESCE(MAX(id), 0) INTO last_mail FROM mails;
    -- The default line-up too, or it would be copied
    UPDATE games_teamcomp SET idgoalkeeper = (SELECT MIN(id) FROM players WHERE date_retire IS NOT NULL)
    WHERE id = line_up.id OR (id_club = line_up.id_club AND season_number = 0);

    IF teamcomp_check_and_try_populate_if_error(line_up.id) IS NOT TRUE THEN
        RAISE EXCEPTION 'FAIL: the line-up with a retired player is not repaired';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM mails WHERE id > last_mail AND id_club_to = line_up.id_club
        AND message LIKE '%{idTeamcomp:' || line_up.id || ',%') THEN
        RAISE EXCEPTION 'FAIL: no mail about the repaired line-up';
    END IF;
END $$;

SELECT 'PASS: results are told to the right clubs, and written in their history' AS result;

ROLLBACK;
