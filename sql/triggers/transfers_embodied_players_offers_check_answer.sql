-- Checks the answer of a user to an offer made to the player they embody.
--
-- Only the user who embodies the player can answer, and only once: see the
-- policies (sql/migrations/20261230_security_4_lineups_transfers.sql).
CREATE OR REPLACE FUNCTION public.trigger_transfers_embodied_players_offers_check_answer()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = public, extensions, pg_temp
AS $function$
DECLARE
    rec_player RECORD;
BEGIN
    IF NEW.is_accepted IS NOT TRUE THEN
        RETURN NEW;
    END IF;

    IF NEW.date_limit < NOW() THEN
        RAISE EXCEPTION 'This offer has expired';
    END IF;

    ------ Locked: two offers cannot be accepted at the same time
    SELECT id_club, date_retire INTO rec_player FROM players WHERE id = NEW.id_player FOR UPDATE;
    IF rec_player.id_club IS NOT NULL THEN
        RAISE EXCEPTION 'You have to leave your current club before accepting an offer';
    END IF;
    IF rec_player.date_retire IS NOT NULL THEN
        RAISE EXCEPTION 'A retired player cannot accept an offer';
    END IF;

    RETURN NEW;
END;
$function$;

CREATE OR REPLACE TRIGGER transfers_embodied_players_offers_check_answer_trigger
BEFORE UPDATE ON public.transfers_embodied_players_offers
FOR EACH ROW WHEN (current_user = 'authenticated')
EXECUTE FUNCTION public.trigger_transfers_embodied_players_offers_check_answer();
