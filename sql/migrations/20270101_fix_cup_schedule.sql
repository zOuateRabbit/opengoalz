-- The clubs of an international cup are sorted by league points once for each
-- game. Clubs with the same points could change places from one game to the next:
-- some played twice the same week, and others not at all. Now the id of the club
-- separates them. Same for the ranking before the final games.
--
-- The games of week 13, season 4 of the multiverse 1 (2 January 2027) are
-- corrected if they have not started:
--   87650: 107 - 4 becomes 107 - 35 (4 also plays 57)
--   87668: 24 - 62 becomes 46 - 80 (24 also plays 18, and 62 plays 94)
--
-- Run it with psql AS postgres from this folder (\ir reads the files of the
-- functions). Safe to run several times.

BEGIN;

-- Same order as the engine, to never block each other
LOCK TABLE multiverses IN SHARE ROW EXCLUSIVE MODE;

\ir ../functions/main/main_populate_game.sql

DO $$
DECLARE
    change RECORD;
BEGIN
    FOR change IN
        SELECT * FROM (VALUES
            (87650, FALSE, 4, 35, 87651),
            (87668, TRUE, 24, 46, 87667),
            (87668, FALSE, 62, 80, 87669)
        ) AS v(id_game, is_left, id_old, id_new, id_other_game)
    LOOP
        -- Nothing if the game has started, or is already corrected
        UPDATE games SET
            id_club_left = CASE WHEN change.is_left THEN change.id_new ELSE id_club_left END,
            elo_left = CASE WHEN change.is_left THEN (SELECT elo_points FROM clubs WHERE id = change.id_new) ELSE elo_left END,
            id_club_right = CASE WHEN change.is_left THEN id_club_right ELSE change.id_new END,
            elo_right = CASE WHEN change.is_left THEN elo_right ELSE (SELECT elo_points FROM clubs WHERE id = change.id_new) END
        WHERE id = change.id_game AND id_multiverse = 1 AND season_number = 4 AND week_number = 13
        AND is_playing IS NULL
        AND CASE WHEN change.is_left THEN id_club_left ELSE id_club_right END = change.id_old;
        CONTINUE WHEN NOT FOUND;

        UPDATE clubs SET id_games = ARRAY_REMOVE(id_games, change.id_game) WHERE id = change.id_old;
        UPDATE clubs SET id_games = id_games || change.id_game::bigint WHERE id = change.id_new;
        UPDATE games_teamcomp SET id_game = CASE WHEN id_club = change.id_new THEN change.id_game ELSE change.id_other_game END
        WHERE id_club IN (change.id_old, change.id_new) AND season_number = 4 AND week_number = 13;
    END LOOP;
END $$;

COMMIT;
