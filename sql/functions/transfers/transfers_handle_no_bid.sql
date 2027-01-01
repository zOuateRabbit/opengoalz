-- The sale of a player of a club ended without a bid: he leaves if he was fired or
-- asked to leave, otherwise he stays.
-- rec_player comes from transfers_handle_transfers.
CREATE OR REPLACE FUNCTION public.transfers_handle_no_bid(rec_player RECORD)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
BEGIN

    ------ The player asked to leave the club or was fired: he leaves
    IF rec_player.transfer_status IN ('Fired', 'Asked to leave') THEN

        -- Insert a message to say that the player left the club
        INSERT INTO mails (id_club_to, sender_role, is_transfer_info, title, message) VALUES
            (rec_player.id_club, 'Treasurer', TRUE,
            rec_player.magic_string_player || ' found no bidder and leaves the club',
            rec_player.magic_string_player || ' has not received any bid, the selling is over and he is not part of the club anymore. He is now clubless and was removed from the club''s teamcomps.');

        PERFORM transfers_mail_followers(rec_player.id,
            rec_player.magic_string_player || ' (followed) found no bidder and leaves ' || rec_player.magic_string_club,
            'The transfer of ' || rec_player.magic_string_player || ' (followed) has been canceled because no bids were made. He is now clubless');

        -- Insert a new row in the clubs_history table
        INSERT INTO clubs_history
            (id_club, description)
            VALUES (
                rec_player.id_club,
                rec_player.magic_string_player || ' left the club and is now clubless because no bids were made on him'
        );

        -- Insert a new row in the players_history table
        INSERT INTO players_history
            (id_player, id_club, is_transfer_description, description)
            VALUES (
                rec_player.id, rec_player.id_club, TRUE,
                'Left ' || rec_player.magic_string_club || ' because no bids were made on him'
        );

        -- Update the player to set him as clubless
        UPDATE players SET
            id_club = NULL,
            date_arrival = date_bid_end,
            transfer_status = 'Free Player',
            shirt_number = NULL,
            expenses_payed = 0,
            expenses_missed = 0,
            motivation = 60 + random() * 30,
            transfer_price = 100,
            date_bid_end = date_trunc('minute', NOW()) + (INTERVAL '1 week' / rec_player.multiverse_speed)
        WHERE id = rec_player.id;

        PERFORM transfers_repair_teamcomps(rec_player.id, rec_player.id_club);
        PERFORM transfers_replace_bot_player(rec_player, ' joined the club because of a lack of players');

    ------ Otherwise he stays in the club
    ELSE

        -- Insert a message to say that the player was not sold
        INSERT INTO mails (
            id_club_to, sender_role, is_transfer_info, title, message)
        VALUES
            (rec_player.id_club, 'Treasurer', TRUE,
            rec_player.magic_string_player || ' not sold and stays in the club',
            rec_player.magic_string_player || ' has not received any bid, the selling is canceled and he will stay in the club');

        PERFORM transfers_mail_followers(rec_player.id,
            rec_player.magic_string_player || ' (followed) found no bidder so stays in ' || rec_player.magic_string_club,
            'The transfer of ' || rec_player.magic_string_player || ' (followed) has been canceled because no bids were made. He stays in ' || rec_player.magic_string_club);

        -- Insert a new row in the players_history table
        INSERT INTO players_history
            (id_player, id_club, is_transfer_description, description)
        VALUES (
            rec_player.id, rec_player.id_club, TRUE,
            'Put on transfer list by ' || rec_player.magic_string_club || ' but no bids were made'
        );

        -- Update the player to remove the date bid end
        UPDATE players SET
            date_bid_end = NULL,
            transfer_price = NULL,
            transfer_status = NULL
        WHERE id = rec_player.id;

    END IF;

END;
$function$
;
