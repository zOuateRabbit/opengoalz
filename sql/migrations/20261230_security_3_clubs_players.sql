-- Security, piece 3: clubs and players.
--
-- Before: any logged-in user could change any column of any club or player.
-- After: three locks.
--   1. Grants: only the columns that the app updates.
--   2. Row level security: only the clubs of the user (or a free club, taken
--      under their own name), the players of these clubs, and the player that
--      the user embodies.
--   3. Triggers: only correct values.
--
-- Reading does not change.
--
-- Run it with psql from this folder (\ir reads the files of the functions).
-- Safe to run several times. If piece 2 is run again, run this one after it
-- (piece 2 closes my_username).

BEGIN;

\ir ../functions/security/my_username.sql
\ir ../triggers/clubs_check_user_update.sql
\ir ../triggers/players_check_user_update.sql

REVOKE EXECUTE ON FUNCTION
    public.my_username,
    public.trigger_clubs_check_user_update,
    public.trigger_players_check_user_update
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.my_username TO authenticated;

------ Lock 1: columns
REVOKE ALL ON public.clubs, public.players FROM authenticated;
GRANT SELECT ON public.clubs, public.players TO authenticated;
GRANT UPDATE (
    username, id_country, -- To take over a free club
    name, location,
    expenses_training_target, expenses_scouts_target,
    id_coach, id_scout
) ON public.clubs TO authenticated;
GRANT UPDATE (
    date_bid_end, transfer_price, transfer_status,
    date_end_contract,
    expenses_missed_to_pay_in_priority,
    shirt_number, training_coef, notes, notes_small
) ON public.players TO authenticated;

------ Lock 2: rows
DROP POLICY IF EXISTS "Enable update for all users" ON public.clubs;
DROP POLICY IF EXISTS "Users update their clubs or take a free one" ON public.clubs;
CREATE POLICY "Users update their clubs or take a free one" ON public.clubs
    FOR UPDATE TO authenticated
    USING (username IS NULL OR username = (SELECT public.my_username()))
    WITH CHECK (username = (SELECT public.my_username()));

DROP POLICY IF EXISTS "Enable update for users based on username of authenticated" ON public.players;
DROP POLICY IF EXISTS "Users update the players of their clubs or their embodied one" ON public.players;
CREATE POLICY "Users update the players of their clubs or their embodied one" ON public.players
    FOR UPDATE TO authenticated
    USING (
        username = (SELECT public.my_username())
        OR id_club IN (SELECT id FROM public.clubs WHERE clubs.username = (SELECT public.my_username()))
    )
    WITH CHECK (
        username = (SELECT public.my_username())
        OR id_club IN (SELECT id FROM public.clubs WHERE clubs.username = (SELECT public.my_username()))
    );

NOTIFY pgrst, 'reload schema';

COMMIT;
