-- Players may retire at their club from 35 years old, and become its coach or
-- scout. Before, only the players without a club retired: no club could find a
-- scout, nor replace its first coach (docs/ENGINE_BUGS.md, number 5).
--
-- Also: the club gets the mail when a player retires (it was only sent if the
-- player was already the coach), and the staff doesn't ask to leave.
--
-- Run it with psql from this folder (\ir reads the files of the functions).
-- Safe to run several times.

BEGIN;

\ir ../functions/players/trigger_player_handle_retire.sql
\ir ../functions/players/players_handle_retirement.sql
\ir ../functions/main/main_handle_players.sql

COMMIT;
