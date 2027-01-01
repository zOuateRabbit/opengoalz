CREATE OR REPLACE FUNCTION public.trigger_teamcomps_check_error_in_teamcomp()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
BEGIN
    -- Call the reusable function
    PERFORM teamcomp_check_or_correct_errors(
        inp_id_teamcomp := NEW.id,
        inp_bool_try_to_correct := FALSE,
        inp_bool_notify_user := FALSE 
    );

    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trigger_teamcomps_check_error_in_teamcomp ON public.games_teamcomp;
CREATE TRIGGER trigger_teamcomps_check_error_in_teamcomp
AFTER UPDATE OF idgoalkeeper, idleftbackwinger, idleftcentralback, idcentralback, idrightcentralback, idrightbackwinger, idleftwinger, idleftmidfielder, idcentralmidfielder, idrightmidfielder, idrightwinger, idleftstriker, idcentralstriker, idrightstriker, idsub1, idsub2, idsub3, idsub4, idsub5, idsub6, idsub7 ON public.games_teamcomp
FOR EACH ROW
EXECUTE FUNCTION public.trigger_teamcomps_check_error_in_teamcomp();
