-- A club without a manager gets a new player for the one who left.
-- Nothing for the other clubs. rec_player comes from transfers_handle_transfers.
CREATE OR REPLACE FUNCTION public.transfers_replace_bot_player(
    rec_player RECORD,
    inp_history_text text) -- After the name of the new player, in the history of the club
 RETURNS void
 LANGUAGE plpgsql
AS $function$
DECLARE
    loc_tmp INT8; -- Id of the new player
BEGIN

    IF rec_player.id_club IS NULL OR (SELECT username FROM clubs WHERE id = rec_player.id_club) IS NOT NULL THEN
        RETURN;
    END IF;

    -- Create a new player to replace the one that left
    loc_tmp := players_create_player(
        inp_id_multiverse := rec_player.id_multiverse,
        inp_id_club := rec_player.id_club,
        inp_id_country := rec_player.id_country,
        inp_age := 15 + RANDOM() * 5,
        inp_shirt_number := rec_player.shirt_number,
        inp_notes := 'New player replacing ' || rec_player.full_name,
        inp_stats_better_player := 1.0
    );

    -- Store in the club history
    INSERT INTO clubs_history
        (id_club, description)
    VALUES (
        rec_player.id_club,
        string_parser(inp_entity_type := 'idPlayer', inp_id := loc_tmp) || inp_history_text);

END;
$function$
;
