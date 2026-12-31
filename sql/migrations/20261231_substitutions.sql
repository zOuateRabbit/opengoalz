-- Substitutions: the match engine plays the orders saved in the app.
--
-- 5 per game at most. An order that is not possible is skipped, with the reason in
-- game_orders.error. The clubs without a manager replace their tired players in
-- the second half. Only the players on the pitch score, pass and defend.
--
-- Run it with psql AS postgres from this folder (\ir reads the files of the
-- functions): as supabase_admin, everybody could call the new functions.
-- Safe to run several times.

BEGIN;

-- Its parameters change
DROP FUNCTION IF EXISTS public.simulate_game_handle_orders(int8, _int8, _int8, int8, int8, timestamp, int8, record);

\ir ../functions/simulate_game/simulate_game_handle_orders.sql
\ir ../functions/simulate_game/simulate_game_bot_substitutions.sql
\ir ../functions/simulate_game/simulate_game_goal_opportunity.sql
\ir ../functions/simulate_game/simulate_game_main.sql

COMMIT;
