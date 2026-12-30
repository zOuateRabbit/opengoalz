-- Security, piece 4: line-ups, game orders, favorite and poached players, bids,
-- offers to embodied players.
--
-- Before: any logged-in user could read and change all of them.
-- After:
--   line-ups, game orders: changed by the manager, until the game starts
--   favorite, poached players: only seen and changed by the manager
--   bids: only made through transfers_handle_new_bid
--   offers: only made through transfers_handle_new_embodied_player_offer,
--     and answered once by the user who embodies the player
--
-- Also clears the notes of the club when a player changes club.
--
-- Reading the line-ups of the others: see 20261230_security_4b_hidden_lineups.sql
--
-- Run it with psql from this folder (\ir reads the files of the functions).
-- Safe to run several times. If piece 2 is run again, run piece 3 after it.

BEGIN;

\ir ../functions/teamcomps/teamcomp_copy_previous.sql
\ir ../triggers/players_clear_club_notes.sql
\ir ../triggers/players_followed_check_user_change.sql
\ir ../triggers/transfers_embodied_players_offers_check_answer.sql

REVOKE EXECUTE ON FUNCTION
    public.trigger_players_clear_club_notes,
    public.trigger_players_followed_check_user_change,
    public.trigger_transfers_embodied_players_offers_check_answer
FROM PUBLIC, anon, authenticated;

------ Lock 1: columns
REVOKE ALL ON
    public.games_teamcomp, public.game_orders, public.players_favorite, public.players_poaching,
    public.transfers_bids, public.transfers_embodied_players_offers
FROM authenticated;
GRANT SELECT ON
    public.games_teamcomp, public.game_orders, public.players_favorite, public.players_poaching,
    public.transfers_bids, public.transfers_embodied_players_offers
TO authenticated;

GRANT UPDATE (
    name, description,
    idgoalkeeper, idleftbackwinger, idleftcentralback, idcentralback, idrightcentralback, idrightbackwinger,
    idleftwinger, idleftmidfielder, idcentralmidfielder, idrightmidfielder, idrightwinger,
    idleftstriker, idcentralstriker, idrightstriker,
    idsub1, idsub2, idsub3, idsub4, idsub5, idsub6, idsub7
) ON public.games_teamcomp TO authenticated;

GRANT INSERT (id_teamcomp, id_player_out, id_player_in, minute, condition), DELETE
    ON public.game_orders TO authenticated;

-- (id: the app sends it in its updates, a trigger refuses to change it)
GRANT INSERT (id_club, id_player, notes, date_delete), UPDATE (id, notes, date_delete), DELETE
    ON public.players_favorite TO authenticated;
GRANT INSERT (id_club, id_player, notes, date_delete, investment_target, max_price),
    UPDATE (id, notes, date_delete, investment_target, max_price, to_delete)
    ON public.players_poaching TO authenticated;

GRANT UPDATE (is_accepted) ON public.transfers_embodied_players_offers TO authenticated;

------ Lock 2: rows
-- Line-ups
DROP POLICY IF EXISTS "Enable update for all users" ON public.games_teamcomp;
DROP POLICY IF EXISTS "Managers update their line-ups until the game" ON public.games_teamcomp;
CREATE POLICY "Managers update their line-ups until the game" ON public.games_teamcomp
    FOR UPDATE TO authenticated
    USING (NOT is_played AND id_club IN (SELECT id FROM public.clubs WHERE username = (SELECT public.my_username())));

-- Game orders: whoever can read the line-up can read its orders
DROP POLICY IF EXISTS "Enable all for all users" ON public.game_orders;
DROP POLICY IF EXISTS "Read the orders of the visible line-ups" ON public.game_orders;
DROP POLICY IF EXISTS "Managers add orders until the game" ON public.game_orders;
DROP POLICY IF EXISTS "Managers delete orders until the game" ON public.game_orders;
CREATE POLICY "Read the orders of the visible line-ups" ON public.game_orders
    FOR SELECT TO authenticated
    USING (EXISTS (SELECT 1 FROM public.games_teamcomp WHERE games_teamcomp.id = id_teamcomp));
CREATE POLICY "Managers add orders until the game" ON public.game_orders
    FOR INSERT TO authenticated
    WITH CHECK (EXISTS (
        SELECT 1 FROM public.games_teamcomp
        JOIN public.clubs ON clubs.id = games_teamcomp.id_club
        WHERE games_teamcomp.id = id_teamcomp AND NOT is_played AND clubs.username = (SELECT public.my_username())));
CREATE POLICY "Managers delete orders until the game" ON public.game_orders
    FOR DELETE TO authenticated
    USING (EXISTS (
        SELECT 1 FROM public.games_teamcomp
        JOIN public.clubs ON clubs.id = games_teamcomp.id_club
        WHERE games_teamcomp.id = id_teamcomp AND NOT is_played AND clubs.username = (SELECT public.my_username())));

-- Favorite and poached players
DROP POLICY IF EXISTS "Enable all for authenticated users only" ON public.players_favorite;
DROP POLICY IF EXISTS "Managers handle their favorite players" ON public.players_favorite;
CREATE POLICY "Managers handle their favorite players" ON public.players_favorite
    FOR ALL TO authenticated
    USING (id_club IN (SELECT id FROM public.clubs WHERE username = (SELECT public.my_username())));
DROP POLICY IF EXISTS "Enable all for authenticated users only" ON public.players_poaching;
DROP POLICY IF EXISTS "Managers handle their poached players" ON public.players_poaching;
CREATE POLICY "Managers handle their poached players" ON public.players_poaching
    FOR ALL TO authenticated
    USING (id_club IN (SELECT id FROM public.clubs WHERE username = (SELECT public.my_username())));

-- Bids
DROP POLICY IF EXISTS "All for all users" ON public.transfers_bids;
DROP POLICY IF EXISTS "Read all bids" ON public.transfers_bids;
CREATE POLICY "Read all bids" ON public.transfers_bids
    FOR SELECT TO authenticated USING (true);

-- Offers to embodied players
DROP POLICY IF EXISTS "ALL for all" ON public.transfers_embodied_players_offers;
DROP POLICY IF EXISTS "Read all offers" ON public.transfers_embodied_players_offers;
DROP POLICY IF EXISTS "Embodied players answer their offers once" ON public.transfers_embodied_players_offers;
CREATE POLICY "Read all offers" ON public.transfers_embodied_players_offers
    FOR SELECT TO authenticated USING (true);
CREATE POLICY "Embodied players answer their offers once" ON public.transfers_embodied_players_offers
    FOR UPDATE TO authenticated
    USING (is_accepted IS NULL AND id_player IN (SELECT id FROM public.players WHERE username = (SELECT public.my_username())))
    WITH CHECK (is_accepted IS NOT NULL);

NOTIFY pgrst, 'reload schema';

COMMIT;
