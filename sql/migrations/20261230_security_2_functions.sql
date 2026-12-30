-- Security, piece 2: functions.
--
-- Before: any logged-in user could call all the functions of the game, for any
-- club or player.
-- After: only the 7 functions used by the app, and each one checks that the
-- club or the player belongs to the user.
--
-- Also fixes transfers_handle_new_bid (cash of outbid clubs never given back,
-- max price charged to the wrong club).
--
-- Run it with psql from this folder (\ir reads the files of the functions).
-- Safe to run several times.

BEGIN;

------ The functions, with their new checks
\ir ../functions/security/security_checks.sql
\ir ../functions/players/player_change_shirt_number.sql
\ir ../functions/players/players_create_player.sql
\ir ../functions/players/players_handle_embodied_player.sql
\ir ../functions/players/players_increase_stats_from_training_points.sql
\ir ../functions/teamcomps/teamcomp_copy_previous.sql
\ir ../functions/transfers/transfers_handle_new_bid.sql
\ir ../functions/transfers/transfers_handle_new_embodied_player_offer.sql

------ Triggers started by an update from the app: they call functions that
------ users cannot call any more, so they run with the rights of the owner
ALTER FUNCTION public.trigger_teamcomps_check_error_in_teamcomp()
    SECURITY DEFINER SET search_path = public, extensions, pg_temp;
ALTER FUNCTION public.trigger_transfers_embodied_players_offer_is_accepted_or_refused()
    SECURITY DEFINER SET search_path = public, extensions, pg_temp;

------ Fixed search_path for the triggers that already run as the owner
ALTER FUNCTION public.club_handle_new_user_asignement() SET search_path = public, extensions, pg_temp;
ALTER FUNCTION public.handle_new_user() SET search_path = public, extensions, pg_temp; -- Old, not used any more
ALTER FUNCTION public.players_handle_new_player_created() SET search_path = public, extensions, pg_temp;
ALTER FUNCTION public.trg_club_name_history() SET search_path = public, extensions, pg_temp;
ALTER FUNCTION public.trigger_club_handle_staff_update() SET search_path = public, extensions, pg_temp;
ALTER FUNCTION public.users_handle_user_created() SET search_path = public, extensions, pg_temp;
ALTER FUNCTION public.users_handle_user_deleted() SET search_path = public, extensions, pg_temp;

------ Users can only call the functions used by the app
REVOKE EXECUTE ON ALL ROUTINES IN SCHEMA public FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
    public.player_change_shirt_number,
    public.players_create_player,
    public.players_handle_embodied_player,
    public.players_increase_stats_from_training_points,
    public.teamcomp_copy_previous,
    public.transfers_handle_new_bid,
    public.transfers_handle_new_embodied_player_offer
TO authenticated;

------ A new function is closed to users until it is granted here
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON ROUTINES FROM authenticated;

NOTIFY pgrst, 'reload schema';

COMMIT;
