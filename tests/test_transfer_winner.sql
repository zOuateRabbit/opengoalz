-- Test: when a sale ends, the club with the highest bid gets the player.
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_transfer_winner.sql

BEGIN;

DO $$
DECLARE
    loc_multiverse BIGINT := (SELECT MIN(id) FROM multiverses);
    id_buyer BIGINT; -- Lowest id: has the highest bid
    id_outbid BIGINT; -- Highest id: was outbid
    id_seller BIGINT;
    id_player_test BIGINT;
    seller_cash BIGINT;
    is_clubless BOOLEAN;
    got RECORD;
BEGIN
    SELECT MIN(id), MAX(id), (ARRAY_AGG(id ORDER BY id))[2] INTO id_buyer, id_outbid, id_seller
    FROM clubs WHERE username IS NULL AND id_multiverse = loc_multiverse;

    FOREACH is_clubless IN ARRAY ARRAY[TRUE, FALSE] LOOP
        SELECT MIN(id) INTO id_player_test FROM players
        WHERE id_club = id_seller AND username IS NULL AND date_retire IS NULL AND id_game_currently_playing IS NULL;

        DELETE FROM transfers_bids WHERE id_player = id_player_test;
        UPDATE players SET
            date_bid_end = NOW() + INTERVAL '1 day', transfer_price = 100,
            id_club = CASE WHEN is_clubless THEN NULL ELSE id_club END,
            transfer_status = CASE WHEN is_clubless THEN 'Free Player'::transfer_status ELSE NULL END
        WHERE id = id_player_test;
        UPDATE clubs SET cash = 50000, expenses_transfers_expected = 0, expenses_transfers_done = 0
        WHERE id IN (id_buyer, id_outbid, id_seller);

        PERFORM transfers_handle_new_bid(id_player_test, id_outbid, 1000);
        PERFORM transfers_handle_new_bid(id_player_test, id_buyer, 2000);

        ---- The sale is over
        UPDATE players SET date_bid_end = NOW() - INTERVAL '1 minute' WHERE id = id_player_test;
        PERFORM transfers_handle_transfers(ARRAY[loc_multiverse]);

        SELECT p.id_club, b.cash AS cash_buyer, b.expenses_transfers_done AS done_buyer, o.cash AS cash_outbid, s.cash AS cash_seller,
            (SELECT COUNT(*) FROM transfers_bids WHERE id_player = id_player_test) AS bids_left,
            (SELECT COUNT(*) FROM mails WHERE id_club_to = id_buyer AND created_at = NOW() AND title LIKE '%bought for 2000' AND message IS NOT NULL) AS mails_buyer
        INTO got
        FROM players p, clubs b, clubs o, clubs s
        WHERE p.id = id_player_test AND b.id = id_buyer AND o.id = id_outbid AND s.id = id_seller;

        IF got.id_club IS DISTINCT FROM id_buyer THEN
            RAISE EXCEPTION 'FAIL (clubless: %): club % got the player instead of the highest bidder %', is_clubless, got.id_club, id_buyer;
        END IF;
        seller_cash := CASE WHEN is_clubless THEN 50000 ELSE 52000 END;
        IF got.cash_buyer <> 48000 OR got.done_buyer <> 2000 OR got.cash_outbid <> 50000 OR got.cash_seller <> seller_cash
        OR got.bids_left <> 0 OR got.mails_buyer <> (CASE WHEN is_clubless THEN 1 ELSE 2 END) THEN
            RAISE EXCEPTION 'FAIL (clubless: %): wrong cash, bids or mails: %', is_clubless, got;
        END IF;
    END LOOP;
END $$;

SELECT 'PASS: transfer winner' AS result;

ROLLBACK;
