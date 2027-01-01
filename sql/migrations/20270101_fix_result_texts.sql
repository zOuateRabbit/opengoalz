-- 1. The mails of the last barrage games said "promoted" to the club that went
--    down, and "demoted" to the one that went up.
-- 2. The final games of the international cups were not recognised: nothing in
--    the history of the clubs and players, and only a plain result mail.
-- 3. The rankings in the history of the clubs ended with "of NOT FOUND" instead
--    of the continent. The old lines of the multiverse 1 are repaired.
-- 4. A line-up with a retired player could not be repaired before the game: the
--    mail about it read a table that does not exist, so the club was forfeit.
--
-- Run it with psql AS postgres from this folder (\ir reads the files of the
-- functions). Safe to run several times.

BEGIN;

\ir ../functions/string_parser.sql
\ir ../functions/main/main_handle_season.sql
\ir ../functions/simulate_game/simulate_game_set_is_played.sql

UPDATE public.clubs_history SET
    description = REPLACE(clubs_history.description, ' of NOT FOUND',
        ' of ' || string_parser(inp_entity_type := 'Continent', inp_text := leagues.continent::text))
FROM public.clubs, public.leagues
WHERE clubs.id = clubs_history.id_club
AND clubs.id_multiverse = 1
AND clubs_history.description LIKE '%: Finished % of NOT FOUND'
-- The league is in the text: {idLeague:-14,...}
AND leagues.id = SUBSTRING(clubs_history.description FROM '\{idLeague:(-?\d+),')::bigint
AND leagues.continent IS NOT NULL;

COMMIT;
