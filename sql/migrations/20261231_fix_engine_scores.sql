-- Three bugs of the engine (docs/ENGINE_BUGS.md).
--
-- 1. Performance score: the stats were given in the wrong order (scoring counted
--    as winger play...), so the automatic line-ups chose the wrong players.
-- 2. Centre backs were created with a playmaking up to 10 times too high (max
--    576, for a limit of 100). The existing ones get their passes - 10, what
--    they should have had on average.
-- 3. Poaching: the affinity was reset before lowering the salary of the player.
--
-- Run it with psql from this folder (\ir reads the files of the functions).
-- Safe to run several times.

BEGIN;

-- Not at the same time as the game loop
SET LOCAL lock_timeout = '50s';
LOCK TABLE public.players IN SHARE ROW EXCLUSIVE MODE;

\ir ../functions/players/trigger_players_stats_update_recalculate_all.sql
\ir ../functions/players/players_create_player.sql
\ir ../functions/transfers/transfers_handle_transfers.sql

-- No stat can go above 100 in any other way
UPDATE public.players SET playmaking = GREATEST(passes - 10, 0)
WHERE playmaking > 100 AND date_death IS NULL;

-- Calculates all the scores again, through the trigger (the dead stay at 0)
UPDATE public.players SET keeper = keeper WHERE date_death IS NULL;

COMMIT;
