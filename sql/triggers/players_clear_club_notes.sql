-- The notes of the club are cleared when the player changes club: the next one
-- must not get them.
CREATE OR REPLACE FUNCTION public.trigger_players_clear_club_notes()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path = ''
AS $function$
BEGIN
    NEW.notes := '';
    NEW.notes_small := '';
    RETURN NEW;
END;
$function$;

CREATE OR REPLACE TRIGGER players_clear_club_notes_trigger
BEFORE UPDATE OF id_club ON public.players
FOR EACH ROW WHEN (OLD.id_club IS DISTINCT FROM NEW.id_club)
EXECUTE FUNCTION public.trigger_players_clear_club_notes();
