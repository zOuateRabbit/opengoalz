-- Three indexes were exact copies of the primary key of their table: the primary
-- key does the same work, and each write is a little lighter without them.
-- (players_id_key is also a copy, but many foreign keys depend on it: it stays.)
--
-- Run it with psql AS postgres. Safe to run several times.

BEGIN;

-- Give up rather than block the game if a table is busy
SET LOCAL lock_timeout = '5s';

DROP INDEX IF EXISTS public.idx_players_id;
DROP INDEX IF EXISTS public.idx_clubs_id;
DROP INDEX IF EXISTS public.clubs_history_weekly_id_idx;

COMMIT;
