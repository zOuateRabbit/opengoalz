-- transfers_handle_transfers was too long to read: each way a sale can end is now
-- a function of its own, and what was written several times (mail to the
-- followers, line-ups, new player of a club without a manager) is written once.
-- Same results as before (tests/test_same_results.sql).
--
-- Run it with psql AS postgres from this folder (\ir reads the files of the
-- functions). Safe to run several times.

BEGIN;

\ir ../functions/transfers/transfers_mail_followers.sql
\ir ../functions/transfers/transfers_repair_teamcomps.sql
\ir ../functions/transfers/transfers_replace_bot_player.sql
\ir ../functions/transfers/transfers_handle_no_bid.sql
\ir ../functions/transfers/transfers_handle_sold.sql
\ir ../functions/transfers/transfers_handle_contracts_ended.sql
\ir ../functions/transfers/transfers_handle_transfers.sql

COMMIT;
