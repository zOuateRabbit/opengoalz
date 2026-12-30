-- The note of the user who embodies a player is cleared when this user changes
-- (stops embodying, account deleted...): the next one must not get it.
CREATE OR REPLACE FUNCTION public.trigger_players_clear_user_notes()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path = ''
AS $function$
BEGIN
    NEW.user_notes := '';
    RETURN NEW;
END;
$function$;

CREATE OR REPLACE TRIGGER players_clear_user_notes_trigger
BEFORE UPDATE OF username ON public.players
FOR EACH ROW WHEN (OLD.username IS DISTINCT FROM NEW.username)
EXECUTE FUNCTION public.trigger_players_clear_user_notes();
