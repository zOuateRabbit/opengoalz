-- Checks the line-up before the game, and repairs it if it can.
-- FALSE: the club is forfeit. An error must not stop the other games.
CREATE OR REPLACE FUNCTION public.simulate_game_is_teamcomp_valid(inp_id_teamcomp bigint)
 RETURNS boolean
 LANGUAGE plpgsql
AS $function$
BEGIN
    RETURN COALESCE(teamcomp_check_and_try_populate_if_error(inp_id_teamcomp := inp_id_teamcomp), FALSE);
EXCEPTION
    WHEN OTHERS THEN
        RAISE WARNING 'Line-up %: %', inp_id_teamcomp, SQLERRM;
        RETURN FALSE;
END;
$function$
;
