-- Before a game, an empty slot of the default line-up was filled, but not saved:
-- the club played with 10 players. Same for a 12th player, never taken out.
-- Now both count as errors, so the repaired line-up is saved and the club gets
-- the mail about it.
-- After a sale, only the line-ups of the player who left are repaired: the
-- other ones are often left empty on purpose, to use the default one. And a
-- player who is sold really leaves them: it was done before he changed club, so
-- nothing was removed.
--
-- Run it with psql AS postgres from this folder (\ir reads the files of the
-- functions). Safe to run several times.

BEGIN;

\ir ../functions/teamcomps/teamcomp_check_or_correct_errors.sql
\ir ../functions/transfers/transfers_handle_transfers.sql

COMMIT;
