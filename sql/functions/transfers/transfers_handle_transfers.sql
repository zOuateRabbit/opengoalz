-- DROP FUNCTION public.transfers_handle_transfers(record);

CREATE OR REPLACE FUNCTION public.transfers_handle_transfers(inp_id_multiverse int8[] DEFAULT NULL)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
DECLARE
    rec_player RECORD; -- Record variable to store each row from the query
BEGIN

    ------ Query to select rows to process (bids finished and player is not currently playing a game)
    -- Drop the temporary table if it exists
    DROP TABLE IF EXISTS temp_player_bids;

    -- Create a temporary table to store the query results
    CREATE TEMP TABLE temp_player_bids AS
    SELECT
        players.id, players.transfer_status, players.id_club,
        player_get_full_name(players.id) AS full_name,
        string_parser(inp_entity_type := 'idPlayer', inp_id := players.id) AS magic_string_player,
        CASE
            WHEN players.id_club IS NULL THEN 'NO CLUB'
            ELSE string_parser(inp_entity_type := 'idClub', inp_id := players.id_club)
        END AS magic_string_club,
        players.id_multiverse, players.id_country, players.shirt_number,
        multiverses.speed AS multiverse_speed,
        multiverses.date_handling,
        COUNT(transfers_bids.id) AS bid_count, -- Number of bids for the player
        (ARRAY_AGG(transfers_bids.id_club ORDER BY transfers_bids.amount DESC, transfers_bids.id DESC))[1] AS highest_bid_id_club, -- Club with the highest bid
        string_parser(inp_entity_type := 'idClub', inp_id := (ARRAY_AGG(transfers_bids.id_club ORDER BY transfers_bids.amount DESC, transfers_bids.id DESC))[1]) AS magic_string_highest_bid_club, -- Club with the highest bid
        MAX(transfers_bids.amount) AS highest_bid_amount -- Highest bid amount
    FROM players
    LEFT JOIN transfers_bids ON players.id = transfers_bids.id_player
    LEFT JOIN multiverses ON players.id_multiverse = multiverses.id
    WHERE
        players.date_bid_end < NOW()
        AND players.id_game_currently_playing IS NULL
        AND players.username IS NULL -- Exclude embodied players
        AND (
            inp_id_multiverse IS NULL
            OR players.id_multiverse = ANY(inp_id_multiverse)
        )
    GROUP BY
        players.id, players.transfer_status, players.id_club, multiverses.speed, multiverses.date_handling;

    -- Bulk update for all clubless players without bids
    UPDATE players SET
        date_bid_end = CASE
            -- If the player has been clubless for more than a season, he leaves the transfer market
            WHEN (NOW() - date_arrival) > INTERVAL '14 weeks' / temp_player_bids.multiverse_speed
                THEN NULL
            -- Otherwise, extend the bid end date to next week (TODO: Add random number of days ???)
            ELSE
                date_trunc('minute', NOW() + (INTERVAL '1 week' / temp_player_bids.multiverse_speed))
            END,
        expenses_expected = CEIL(0.1 * expenses_target + 0.5 * expenses_expected),
        transfer_price = 100,
        -- Decrease motivation
        motivation = motivation - 5.0 * random()
    FROM temp_player_bids
    WHERE players.id = temp_player_bids.id
        AND temp_player_bids.transfer_status = 'Free Player'
        AND temp_player_bids.bid_count = 0;

    -- Loop over each player that needs to be handled
    FOR rec_player IN (
        SELECT * FROM temp_player_bids
        WHERE NOT (transfer_status = 'Free Player' AND bid_count = 0)
    ) LOOP

        -- Process each player and their bids
        RAISE NOTICE 'Processing player [%] with highest bid [%]', rec_player.id, rec_player.highest_bid_amount;

        IF rec_player.bid_count > 0 THEN
            PERFORM transfers_handle_sold(rec_player);
        ---- The players without a club and without a bid are in the bulk update above
        ELSIF rec_player.id_club IS NOT NULL THEN
            PERFORM transfers_handle_no_bid(rec_player);
        END IF;

        -- Remove bids for this transfer from the transfer_bids table
        DELETE FROM transfers_bids WHERE id_player = rec_player.id;

    END LOOP;

    PERFORM transfers_handle_contracts_ended(inp_id_multiverse);

    ------ Retire players that have too small motivation and are not in a club
    UPDATE players SET
        date_retire = NOW(),
        id_club = NULL,
        motivation = 70 + random() * 20,
        expenses_missed = 0,
        experience = experience / 4.0
    WHERE date_retire IS NULL
    AND id_club IS NULL
    AND motivation < 10;

    -- Drop the temporary table at the end of the function
    DROP TABLE IF EXISTS temp_player_bids;

END;
$function$
;
