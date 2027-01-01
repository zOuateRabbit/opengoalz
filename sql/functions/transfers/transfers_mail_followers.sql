-- Mail from the scouts to the clubs that follow or poach the player
CREATE OR REPLACE FUNCTION public.transfers_mail_followers(
    inp_id_player bigint,
    inp_title text,
    inp_message text)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
BEGIN
    INSERT INTO mails (id_club_to, sender_role, is_transfer_info, title, message)
    SELECT DISTINCT id_club, 'Scouts', TRUE, inp_title, inp_message
    FROM (
        SELECT id_club FROM players_favorite WHERE id_player = inp_id_player
        UNION
        SELECT id_club FROM players_poaching WHERE id_player = inp_id_player
    ) AS clubs;
END;
$function$
;
