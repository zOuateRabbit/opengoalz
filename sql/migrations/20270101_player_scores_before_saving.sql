-- The scores of a player (performance, target salary, coach and scout) are now
-- filled in before the player is saved, instead of in a second save. Same
-- formulas, same results.
--
-- Run it with psql AS postgres from this folder (\ir reads the file of the
-- function). Safe to run several times.

BEGIN;

-- Give up rather than block the game if the table is busy
SET LOCAL lock_timeout = '5s';

\ir ../functions/players/trigger_players_stats_update_recalculate_all.sql

COMMIT;
