-- simulate_game_main was too long to read, with the same code written for the
-- club on the left, then for the one on the right. Now one function for a club,
-- called twice. The weights of the players are calculated after a substitution
-- instead of every minute: games are faster.
-- Same results as before (tests/test_same_results.sql).
--
-- Run it with psql AS postgres from this folder (\ir reads the files of the
-- functions). Safe to run several times.

BEGIN;

\ir ../functions/simulate_game/simulate_game_forfeit.sql
\ir ../functions/simulate_game/simulate_game_is_teamcomp_valid.sql
\ir ../functions/simulate_game/simulate_game_team_substitutions.sql
\ir ../functions/simulate_game/simulate_game_position_weights.sql
\ir ../functions/simulate_game/simulate_game_team_minute.sql
\ir ../functions/simulate_game/simulate_game_rest.sql
\ir ../functions/simulate_game/simulate_game_main.sql

COMMIT;
