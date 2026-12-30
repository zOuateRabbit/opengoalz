-- Players who ask to leave their club.
--
-- 1. Poaching: the first club able to bid makes a bid. Before, it received its
--    max price as free cash, and a club without a max price blocked the others.
-- 2. They get the status 'Asked to leave': the transfers code expects it, and
--    skipped them without it. If nobody bids, they leave the club.
-- 3. Motivation, form and stamina stay between 0 and 100: they could go below 0.
--
-- Run it with psql from this folder. Safe to run several times.

BEGIN;

\ir ../functions/main/main_handle_players.sql

------ Players who asked to leave before this fix (old way: a negative price)
UPDATE public.players SET transfer_status = 'Asked to leave', transfer_price = ABS(transfer_price)
WHERE transfer_price < 0 AND transfer_status IS NULL
AND date_bid_end IS NOT NULL AND id_club IS NOT NULL;

UPDATE public.players SET motivation = 0 WHERE motivation < 0;

COMMIT;
