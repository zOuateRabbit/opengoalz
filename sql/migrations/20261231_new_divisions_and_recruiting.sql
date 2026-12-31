-- 1. New divisions (docs/ENGINE_BUGS.md, number 4). Taking the last free club of a
--    continent failed. Now the user gets it, and the game loop opens the division
--    below on that continent: its clubs, players and games are created, and the games
--    that should already have been played are simulated. The time doesn't change.
-- 2. The clubs without a manager save up to name their retired players coach or scout.
--
-- Run it with psql from this folder (\ir reads the files of the functions).
-- Safe to run several times.

BEGIN;

\ir ../functions/main/main_generate_games_and_teamcomps.sql
\ir ../functions/leagues/leagues_open_new_divisions.sql
\ir ../functions/main/main_simulate_week_games.sql
\ir ../functions/main/main_handle_multiverse.sql
\ir ../functions/clubs/club_handle_new_user_asignement.sql
\ir ../functions/main/main_handle_clubs_loops.sql
\ir ../functions/players/players_handle_retirement.sql

COMMIT;
