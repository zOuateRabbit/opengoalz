-- DROP FUNCTION public.transfers_handle_new_bid(int8, int8, int8, int8, bool);

-- Place a bid on a player.
--
-- A bid can have a max price: the club then outbids the others by itself, by
-- 1 percent, up to that price (or up to its available cash if it is lower).
-- The cash of the best bid is taken from the club, and given back when another
-- club outbids it.

CREATE OR REPLACE FUNCTION public.transfers_handle_new_bid(
    inp_id_player bigint,
    inp_id_club_bidder bigint,
    inp_amount bigint,
    inp_max_price bigint DEFAULT NULL,
    is_auto boolean DEFAULT FALSE) -- Bid made by the game loop for a poached player
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = public, extensions, pg_temp
AS $function$
DECLARE
    latest_bid RECORD; -- Current highest bid on the player
    rec_player RECORD; -- Player record
    rec_club_bidder RECORD; -- Club bidder record
    loc_cash_bidder bigint; -- Cash that the bidder can use for this bid
    loc_minimum bigint; -- Minimum amount of the new bid
    loc_ceiling_bidder bigint; -- Highest amount the bidder can go up to
    loc_ceiling_latest bigint; -- Highest amount the previous bidder can go up to
    loc_id_club_winner bigint; -- Club that has the best bid at the end
    loc_amount bigint; -- Amount of the best bid at the end
    loc_max_price bigint; -- Max price of the best bid at the end
    loc_id_bid bigint; -- Id of the new bid
    loc_string_player text; -- Name of the player for the mails
BEGIN

    ------ CHECKS
    IF inp_id_player IS NULL THEN
        RAISE EXCEPTION 'Player id cannot be NULL';
    ------ Check: Bid should be at least 100
    ELSIF inp_amount IS NULL OR inp_amount < 100 THEN
        RAISE EXCEPTION 'The amount of the bid cannot be lower than 100 ==> %', inp_amount;
    ------ Check: Club id cannot be null
    ELSIF inp_id_club_bidder IS NULL THEN
        RAISE EXCEPTION 'Club id cannot be null !';
    END IF;

    ------ Check that the club belongs to the user
    PERFORM check_user_owns_club(inp_id_club_bidder);
    IF is_user_call() THEN
        is_auto := FALSE; -- Only for the game loop
    END IF;

    ------ Get the player record, locked: bids on a player are handled one by one
    SELECT players.*, player_get_full_name(players.id) AS full_name INTO rec_player
    FROM players
    WHERE players.id = inp_id_player
    FOR UPDATE OF players;

    ------ CHECKS on the player record
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Player with id % does not exist', inp_id_player;
    ------ Check that the player is for sale
    ELSIF rec_player.date_bid_end IS NULL AND is_auto IS NOT TRUE THEN
        RAISE EXCEPTION 'Cannot bid on % because he is not for sale', rec_player.full_name;
    ------ Check that the bidding time isn't over yet
    ELSIF rec_player.date_bid_end < now() THEN
        IF is_auto THEN
            -- Extend the bidding time by 5 minutes
            UPDATE players SET
                date_bid_end = date_trunc('minute', NOW()) + INTERVAL '5 minutes'
            WHERE id = inp_id_player;
        ELSE
            RAISE EXCEPTION 'Cannot bid on % because the bidding time is over', rec_player.full_name;
        END IF;
    END IF;

    ------ Embodied players choose their club themselves (transfers_embodied_players_offers)
    IF rec_player.username IS NOT NULL THEN
        IF is_auto THEN
            RETURN;
        END IF;
        RAISE EXCEPTION 'Cannot bid on % because he is embodied by a user', rec_player.full_name;
    END IF;

    ------ Get the latest bid made on the player
    SELECT transfers_bids.*, transfers_bids_max_prices.max_price INTO latest_bid
    FROM transfers_bids
    LEFT JOIN transfers_bids_max_prices ON transfers_bids_max_prices.id_bid = transfers_bids.id
    WHERE transfers_bids.id_player = inp_id_player
    ORDER BY transfers_bids.amount DESC, transfers_bids.id DESC
    LIMIT 1;

    ------ Lock the clubs, always in the same order
    PERFORM 1 FROM clubs
    WHERE id IN (inp_id_club_bidder, latest_bid.id_club, rec_player.id_club)
    ORDER BY id
    FOR UPDATE;

    ------ Get the club bidder record
    SELECT * INTO rec_club_bidder FROM clubs WHERE id = inp_id_club_bidder;

    ------ CHECKS on the club bidder record
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Club with id % does not exist', inp_id_club_bidder;
    ------ Check that the multiverse are the same between the club and the player
    ELSIF rec_player.id_multiverse != rec_club_bidder.id_multiverse THEN
        RAISE EXCEPTION 'Player multiverse id (%) is different then the one of the club (%)', rec_player.id_multiverse, rec_club_bidder.id_multiverse;
    END IF;

    ------ Cash available for this bid (with the cash of its own previous bid, given back below)
    loc_cash_bidder := rec_club_bidder.cash
        + CASE WHEN latest_bid.id_club = inp_id_club_bidder THEN latest_bid.amount ELSE 0 END;

    ------ Check: Club should have enough available cash
    IF loc_cash_bidder < inp_amount THEN
        RAISE EXCEPTION '% does not have enough cash (%) to place a bid of % !', rec_club_bidder.name, loc_cash_bidder, inp_amount;
    END IF;

    loc_ceiling_bidder := LEAST(GREATEST(inp_amount, COALESCE(inp_max_price, 0)), loc_cash_bidder);

    ------ Check the minimum: 1 percent more than the latest bid, or the price asked for the first one
    -- (latest_bid.id and not latest_bid: a record is only NOT NULL if all its columns are)
    IF latest_bid.id IS NOT NULL THEN
        loc_minimum := CEIL(latest_bid.amount * 1.01);
    ELSIF is_auto THEN
        loc_minimum := 100;
    ELSE
        loc_minimum := GREATEST(100, ABS(COALESCE(rec_player.transfer_price, 0)));
    END IF;

    IF loc_ceiling_bidder < loc_minimum THEN
        RAISE EXCEPTION 'The new bid (%) should be at least % !', inp_amount, loc_minimum;
    END IF;

    ------ By default the new bidder has the best bid
    loc_id_club_winner := inp_id_club_bidder;
    loc_amount := GREATEST(inp_amount, loc_minimum);
    loc_max_price := inp_max_price;

    ------ If the previous bidder is another club that gave a max price
    IF latest_bid.max_price IS NOT NULL AND latest_bid.id_club <> inp_id_club_bidder THEN

        loc_ceiling_latest := LEAST(
            latest_bid.max_price,
            latest_bid.amount + (SELECT cash FROM clubs WHERE id = latest_bid.id_club));

        -- He goes higher than the new bidder: he keeps the best bid, and pays more
        IF loc_ceiling_latest >= loc_ceiling_bidder THEN
            loc_id_club_winner := latest_bid.id_club;
            loc_amount := LEAST(loc_ceiling_latest, CEIL(loc_ceiling_bidder * 1.01));
            loc_max_price := latest_bid.max_price;

        -- The new bidder goes higher: he pays 1 percent more than the max price of the previous one
        ELSE
            loc_amount := GREATEST(loc_amount,
                LEAST(loc_ceiling_bidder, CEIL(loc_ceiling_latest * 1.01)));
        END IF;
    END IF;

    ------ Cancel the previous bid
    IF latest_bid.id IS NOT NULL THEN

        -- Give the cash back to the previous bidder
        UPDATE clubs SET
            cash = cash + latest_bid.amount,
            expenses_transfers_expected = expenses_transfers_expected - latest_bid.amount
        WHERE id = latest_bid.id_club;

        -- Update the selling club expected revenues
        UPDATE clubs SET
            revenues_transfers_expected = revenues_transfers_expected - latest_bid.amount
        WHERE id = rec_player.id_club;
    END IF;

    ------ Insert the new bid
    INSERT INTO transfers_bids (id_player, id_club, amount, name_club)
    VALUES (rec_player.id, loc_id_club_winner, loc_amount,
        (SELECT name FROM clubs WHERE id = loc_id_club_winner))
    RETURNING id INTO loc_id_bid;

    ------ The max price is kept apart: only the manager of the club can read it
    IF loc_max_price IS NOT NULL THEN
        INSERT INTO transfers_bids_max_prices (id_bid, max_price) VALUES (loc_id_bid, loc_max_price);
    END IF;

    ------ Take the cash of the club that has the best bid
    UPDATE clubs SET
        cash = cash - loc_amount,
        expenses_transfers_expected = expenses_transfers_expected + loc_amount
    WHERE id = loc_id_club_winner;

    ------ Update the selling club expected revenues
    UPDATE clubs SET
        revenues_transfers_expected = revenues_transfers_expected + loc_amount
    WHERE id = rec_player.id_club;

    ------ Send a mail to the club that was outbid
    IF latest_bid.id IS NOT NULL AND latest_bid.id_club <> inp_id_club_bidder THEN
        loc_string_player := string_parser(inp_entity_type := 'idPlayer', inp_id := rec_player.id);

        INSERT INTO mails (id_club_to, sender_role, is_transfer_info, title, message)
        VALUES (
            CASE WHEN loc_id_club_winner = inp_id_club_bidder THEN latest_bid.id_club ELSE inp_id_club_bidder END,
            'Treasurer', TRUE,
            'Outbid on ' || loc_string_player,
            'A new bid of ' || loc_amount || ' was made on ' || loc_string_player || ' by '
                || string_parser(inp_entity_type := 'idClub', inp_id := loc_id_club_winner)
                || '. We no longer have the highest bid');
    END IF;

    ------ Update players table with the new transfer_price and date_bid_end
    UPDATE players SET
        transfer_price = CASE
            WHEN transfer_price < 0 THEN - loc_amount
            ELSE loc_amount
        END,
        date_bid_end = CASE
            WHEN date_bid_end < NOW() + INTERVAL '5 minutes' THEN
                date_trunc('minute', NOW()) + INTERVAL '5 minutes'
            ELSE date_bid_end
        END
    WHERE id = rec_player.id;

END;
$function$
;
