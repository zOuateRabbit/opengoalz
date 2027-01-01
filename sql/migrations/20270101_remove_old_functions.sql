-- Removes the functions that nothing calls any more: not the app, the other
-- functions, the triggers or the scheduled tasks. Their code is kept in
-- sql/archive/20270101_removed_functions.sql.
--
-- Run it with psql AS postgres. Safe to run several times.

BEGIN;

-- Old versions of the simulation
DROP FUNCTION IF EXISTS public.simulate_game_speedy(bigint);
DROP FUNCTION IF EXISTS public.simulate_game_minute_new(record);
DROP FUNCTION IF EXISTS public.simulate_week_games(record, bigint, bigint);
DROP FUNCTION IF EXISTS public.simulate_game_fetch_player_for_event(bigint[], double precision[]);

-- Replaced by multiverse_initialize_leagues_teams_and_players, and by
-- users_handle_user_created and users_handle_user_deleted
DROP FUNCTION IF EXISTS public.initialize_leagues_teams_and_players();
DROP FUNCTION IF EXISTS public.handle_new_user();

-- Never called
DROP FUNCTION IF EXISTS public.is_player_in_teamcomp(bigint, bigint);
DROP FUNCTION IF EXISTS public.teamcomp_fetch_players(bigint);

-- Written for triggers that no longer exist
DROP FUNCTION IF EXISTS public.multiverse_before_delete();
DROP FUNCTION IF EXISTS public.players_pay_expenses_missed();
DROP FUNCTION IF EXISTS public.players_check_club_players_count_no_less_than_16();

-- Tools for the developer, in sql/queries/: to install only when needed.
-- reset_project empties the whole game
DROP FUNCTION IF EXISTS public.reset_project();
DROP FUNCTION IF EXISTS public.simulate_game_n_times(bigint, bigint);

COMMIT;
