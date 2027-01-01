-- Replaces a player who left the club in its line-ups to come. Only the ones
-- where he was: the others are often empty, to use the default one.
-- Call it once the player has changed club.
CREATE OR REPLACE FUNCTION public.transfers_repair_teamcomps(
    inp_id_player bigint,
    inp_id_club bigint) -- The club he left
 RETURNS void
 LANGUAGE plpgsql
AS $function$
DECLARE
    rec_teamcomp RECORD;
BEGIN
    FOR rec_teamcomp IN (
        SELECT id FROM games_teamcomp
        WHERE id_club = inp_id_club
        AND is_played = FALSE
        AND inp_id_player = ANY(teamcomp_fetch_players_id(id)))
    LOOP
        PERFORM teamcomp_check_or_correct_errors(
            inp_id_teamcomp := rec_teamcomp.id,
            inp_bool_try_to_correct := TRUE,
            inp_bool_notify_user := FALSE);
    END LOOP;
END;
$function$
;
