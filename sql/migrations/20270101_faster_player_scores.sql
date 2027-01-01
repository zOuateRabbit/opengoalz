-- The score of a player is calculated about 40 times faster, which makes the
-- weekly update shorter. Same scores (less than 0.0001 apart).
--
-- Run it with psql AS postgres from this folder (\ir reads the file of the
-- function). Safe to run several times.

BEGIN;

\ir ../functions/players/players_calculate_player_best_weight.sql

COMMIT;
