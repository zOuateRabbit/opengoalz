CREATE OR REPLACE FUNCTION public.trg_club_name_history()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
BEGIN
    IF (OLD.name IS DISTINCT FROM NEW.name) THEN
        INSERT INTO public.clubs_history (
            id_club,
            description,
            is_ranking_description,
            is_transfer_description
        ) VALUES (
            NEW.id,
            format('"%s" was renamed to "%s"', OLD.name, NEW.name),
            FALSE,
            FALSE
        );
    END IF;
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS club_name_update_trigger ON public.clubs;
CREATE TRIGGER club_name_update_trigger
AFTER UPDATE OF name ON public.clubs
FOR EACH ROW
EXECUTE FUNCTION public.trg_club_name_history();
