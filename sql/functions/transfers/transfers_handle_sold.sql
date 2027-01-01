-- The sale of a player ended with at least one bid: the highest one wins.
-- rec_player comes from transfers_handle_transfers.
CREATE OR REPLACE FUNCTION public.transfers_handle_sold(rec_player RECORD)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
BEGIN

    ------ The player had no club
    IF rec_player.id_club IS NULL THEN

        -- Insert a message to say that the player was sold
        INSERT INTO mails (
            id_club_to, sender_role, is_transfer_info, title, message)
        VALUES
            (rec_player.highest_bid_id_club, 'Treasurer', TRUE,
            rec_player.magic_string_player || ' (clubless player) bought for ' || rec_player.highest_bid_amount,
            rec_player.magic_string_player || ' who was clubless has been bought for ' || rec_player.highest_bid_amount);

        PERFORM transfers_mail_followers(rec_player.id,
            rec_player.magic_string_player || ' (followed) sold for ' || rec_player.highest_bid_amount,
            rec_player.magic_string_player || ' (followed) who was clubless has been sold for ' || rec_player.highest_bid_amount || ' to ' || rec_player.magic_string_highest_bid_club || '.');

    ------ The player is sold by his club
    ELSE

        -- Insert a message to say that the player was sold
        INSERT INTO mails
            (id_club_to, sender_role, is_transfer_info, title, message)
        VALUES
            (rec_player.id_club, 'Treasurer', TRUE,
                rec_player.magic_string_player || ' sold for ' || rec_player.highest_bid_amount,
                rec_player.magic_string_player || ' has been sold for ' || rec_player.highest_bid_amount || ' to ' || rec_player.magic_string_highest_bid_club || '. He is now not part of the club anymore and has been removed from the club''s teamcomps'),
            (rec_player.highest_bid_id_club, 'Treasurer', TRUE,
                rec_player.magic_string_player || ' bought for ' || rec_player.highest_bid_amount,
                rec_player.magic_string_player || ' has been bought for ' || rec_player.highest_bid_amount || '. I hope he will be a good addition to our team !');

        PERFORM transfers_mail_followers(rec_player.id,
            rec_player.magic_string_player || ' (followed) sold for ' || rec_player.highest_bid_amount,
            rec_player.magic_string_player || ' (followed) has been sold for ' || rec_player.highest_bid_amount || ' from ' || rec_player.magic_string_club || ' to ' || rec_player.magic_string_highest_bid_club || '.');

        -- Update the selling club's cash
        UPDATE clubs SET
            cash = cash + rec_player.highest_bid_amount,
            revenues_transfers_expected = revenues_transfers_expected - rec_player.highest_bid_amount,
            revenues_transfers_done = revenues_transfers_done + rec_player.highest_bid_amount
            WHERE id = rec_player.id_club;

    END IF;

    -- Update the buying club's cash
    UPDATE clubs SET
        expenses_transfers_expected = expenses_transfers_expected - rec_player.highest_bid_amount,
        expenses_transfers_done = expenses_transfers_done + rec_player.highest_bid_amount
    WHERE id = rec_player.highest_bid_id_club;

    -- Insert a new row in the clubs_history table
    INSERT INTO clubs_history
        (id_club, description)
    VALUES (
        rec_player.highest_bid_id_club,
        rec_player.magic_string_player || ' joined the club for ' || rec_player.highest_bid_amount
    );

    -- Insert a new row in the players_history table
    INSERT INTO players_history
        (id_player, id_club, is_transfer_description, description)
        VALUES (
            rec_player.id, rec_player.id_club, TRUE,
            'Joined ' || rec_player.magic_string_highest_bid_club || ' for ' || rec_player.highest_bid_amount
        );

    -- Update the player
    UPDATE players SET
        id_club = rec_player.highest_bid_id_club,
        date_arrival = date_bid_end,
        motivation = 70 + random() * 30,
        -- +25%, minus the affinity for the club (0 to 100: the salary must stay above 0)
        expenses_expected = expenses_expected *
            (125 - clamp(COALESCE((SELECT affinity FROM players_poaching WHERE id_player = rec_player.id AND id_club = rec_player.highest_bid_id_club), 0), 0, 100)) / 100.0,
        transfer_price = NULL,
        transfer_status = NULL,
        date_bid_end = NULL
    WHERE id = rec_player.id;

    -- Only now: he must be in the other club
    PERFORM transfers_repair_teamcomps(rec_player.id, rec_player.id_club);

    -- Reset the poaching of the player (after his salary, which uses the affinity)
    UPDATE players_poaching SET
        investment_target = 0,
        affinity = 0
    WHERE id_player = rec_player.id;

    PERFORM transfers_replace_bot_player(rec_player, ' joined the squad because of a lack of players');

END;
$function$
;
