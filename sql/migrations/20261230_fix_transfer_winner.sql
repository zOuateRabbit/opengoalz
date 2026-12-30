-- When a sale ends, the club with the highest bid gets the player.
--
-- Before: it was the bidding club with the highest id. And selling a player who
-- had a club crashed (mail without title), which stops the whole multiverse.
--
-- Run it with psql from this folder (\ir reads the file of the function).
-- Safe to run several times.

BEGIN;

\ir ../functions/transfers/transfers_handle_transfers.sql

COMMIT;
