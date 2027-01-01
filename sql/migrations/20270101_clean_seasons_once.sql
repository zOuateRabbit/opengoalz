-- The cleanup of each hour read the whole history of the players (2 million
-- rows, 9 seconds) to look for old seasons. It now does it once for each new
-- season, and remembers it in multiverses.season_cleaned.
--
-- Run it with psql AS postgres from this folder (\ir reads the file of the
-- procedure). Safe to run several times.

BEGIN;

-- Give up rather than block the game if the table is busy
SET LOCAL lock_timeout = '5s';

ALTER TABLE public.multiverses ADD COLUMN IF NOT EXISTS season_cleaned bigint;
COMMENT ON COLUMN public.multiverses.season_cleaned IS 'Last season for which clean_data deleted the old seasons';

\ir ../functions/cleaning/clean_data.sql

COMMIT;
