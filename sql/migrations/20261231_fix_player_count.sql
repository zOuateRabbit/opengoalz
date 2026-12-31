-- The number of players of a club (clubs.number_players) was one too high for most
-- clubs: their first coach was counted when he arrived, then retired, and
-- retiring did not count again (fixed by 20261231_retirement_at_the_club.sql).
--
-- 1. A player who retires and leaves at the same moment is taken off too.
-- 2. All the clubs are counted again.
--
-- Run it with psql AS postgres from this folder (\ir reads the file of the
-- function). Safe to run several times.

BEGIN;

\ir ../functions/players/trigger_player_count_of_club.sql

UPDATE public.clubs SET number_players = counted.number
FROM (
    SELECT clubs.id, COUNT(players.id) AS number
    FROM public.clubs
    LEFT JOIN public.players ON players.id_club = clubs.id AND players.date_retire IS NULL
    GROUP BY clubs.id
) AS counted
WHERE counted.id = clubs.id AND clubs.number_players <> counted.number;

COMMIT;
