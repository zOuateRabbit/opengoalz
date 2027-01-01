-- Players whose contract ended leave their club.
CREATE OR REPLACE FUNCTION public.transfers_handle_contracts_ended(inp_id_multiverse int8[] DEFAULT NULL)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
DECLARE
    rec_player RECORD; -- Record variable to store each row from the query
BEGIN

    ------ Handle players that have their contract ended
    FOR rec_player IN (
        SELECT *, player_get_full_name(id) AS full_name,
            string_parser(inp_entity_type := 'idPlayer', inp_id := id) AS magic_string_player,
            string_parser(inp_entity_type := 'idClub', inp_id := id_club) AS magic_string_club
        FROM players
        WHERE date_end_contract < NOW()
            AND id_game_currently_playing IS NULL
            AND (
                inp_id_multiverse IS NULL
                OR id_multiverse = ANY(inp_id_multiverse)
            )
    ) LOOP

        ---- Insert a message to say that the embodied player has left the club
        INSERT INTO mails (id_club_to, sender_role, is_transfer_info, title, message)
        VALUES
            (rec_player.id_club, 'Coach', TRUE,
            rec_player.magic_string_player || ' contract ended',
            rec_player.magic_string_player || ' contract ended, he left the club, let''s hope he will find what he is looking for');

        ---- Send mail to the clubs following and poaching the player
        PERFORM transfers_mail_followers(rec_player.id,
            rec_player.magic_string_player || ' (followed) contract ended',
            rec_player.magic_string_player || ' (followed) contract ended and he is now clubless, it''s probably a good time to make a move !');

        ---- Update the player to set him as clubless
        UPDATE players SET
            id_club = NULL,
            date_arrival = date_end_contract,
            date_end_contract = NULL,
            expenses_payed = 0,
            expenses_missed = 0,
            motivation = 60 + random() * 30
        WHERE id = rec_player.id;

        ---- Insert a new row in the players_history table
        INSERT INTO players_history
            (id_player, id_club, is_transfer_description, description)
        VALUES (
            rec_player.id, rec_player.id_club, TRUE,
            'Contract ended and left ' || rec_player.magic_string_club
        );

    END LOOP;

END;
$function$
;
