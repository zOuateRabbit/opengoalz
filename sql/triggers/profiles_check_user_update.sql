-- Checks the values when a user updates their profile directly from the app.
CREATE OR REPLACE FUNCTION public.trigger_profiles_check_user_update()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = public, extensions, pg_temp
AS $function$
BEGIN
    IF NEW.id_default_club IS DISTINCT FROM OLD.id_default_club AND NEW.id_default_club IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM clubs WHERE id = NEW.id_default_club AND username = OLD.username) THEN
        RAISE EXCEPTION 'The default club must be one of your clubs';
    END IF;
    RETURN NEW;
END;
$function$;

CREATE OR REPLACE TRIGGER profiles_check_user_update_trigger
BEFORE UPDATE ON public.profiles
FOR EACH ROW WHEN (current_user = 'authenticated')
EXECUTE FUNCTION public.trigger_profiles_check_user_update();
