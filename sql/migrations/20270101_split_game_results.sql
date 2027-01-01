-- simulate_game_set_is_played was too long to read: the texts of the mails, the
-- history of the cups and the promotions are now in functions of their own.
-- Same results as before (tests/test_same_results.sql).
--
-- Run it with psql AS postgres from this folder (\ir reads the files of the
-- functions). Safe to run several times.

BEGIN;

\ir ../functions/simulate_game/simulate_game_result_texts.sql
\ir ../functions/simulate_game/simulate_game_result_history.sql
\ir ../functions/simulate_game/simulate_game_result_promotions.sql
\ir ../functions/simulate_game/simulate_game_set_is_played.sql

COMMIT;
