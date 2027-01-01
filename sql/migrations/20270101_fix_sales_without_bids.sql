-- 1. A player of a club on sale without a transfer status, and without a bid, was
--    never handled: the sale had no end. Now he stays in his club.
-- 2. The players without a club and without motivation retired in all the
--    multiverses, even the stopped ones, instead of the one being handled.
--
-- Run it with psql AS postgres from this folder (\ir reads the files of the
-- functions). Safe to run several times.

BEGIN;

\ir ../functions/transfers/transfers_handle_transfers.sql

COMMIT;
