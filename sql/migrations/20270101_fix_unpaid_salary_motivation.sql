-- A player who misses less than a week of salary loses motivation too: the weeks
-- were rounded down (division of two integers), so it counted for nothing.
-- Below a week the loss is proportional; a full week still costs 10.
--
-- Run it with psql AS postgres from this folder (\ir reads the file of the
-- function). Safe to run several times.

BEGIN;

\ir ../functions/main/main_handle_players.sql

COMMIT;
