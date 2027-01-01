-- Test: a sale without a bid always ends, and the players who have no motivation
-- left only retire in the multiverse that is handled.
-- Changes nothing: everything is rolled back. Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_sales_without_bids.sql

BEGIN;

-- Same order as the engine, to never block each other
LOCK TABLE multiverses IN SHARE ROW EXCLUSIVE MODE;

DO $$
DECLARE
    loc_multiverse BIGINT := (SELECT MIN(id) FROM multiverses);
    ids BIGINT[]; -- Two players of a club
    ids_free BIGINT[]; -- Two players without a club
    id_club_test BIGINT;
    got RECORD;
BEGIN
    SELECT MIN(id) INTO id_club_test FROM clubs WHERE id_multiverse = loc_multiverse;
    SELECT ARRAY_AGG(id) INTO ids FROM (SELECT id FROM players
        WHERE id_club = id_club_test AND date_retire IS NULL AND username IS NULL ORDER BY id LIMIT 2) AS p;
    SELECT ARRAY_AGG(id) INTO ids_free FROM (SELECT id FROM players
        WHERE id_multiverse = loc_multiverse AND id_club IS NULL AND date_retire IS NULL AND username IS NULL ORDER BY id LIMIT 2) AS p;

    ---- Nobody retires when another multiverse is handled
    UPDATE players SET motivation = 5, date_bid_end = NULL WHERE id = ids_free[1];
    PERFORM transfers_handle_transfers(ARRAY[-1]);
    IF (SELECT date_retire FROM players WHERE id = ids_free[1]) IS NOT NULL THEN
        RAISE EXCEPTION 'FAIL: a player retired while another multiverse was handled';
    END IF;

    ---- Sales over, without a bid: with a status or not, in a club or not
    DELETE FROM transfers_bids WHERE id_player = ANY(ids || ids_free);
    UPDATE players SET date_bid_end = NOW() - INTERVAL '1 minute', transfer_price = 100 WHERE id = ANY(ids) OR id = ids_free[2];
    UPDATE players SET transfer_status = NULL WHERE id = ids[1];
    UPDATE players SET transfer_status = 'Transfered' WHERE id = ids[2];
    UPDATE players SET transfer_status = NULL, motivation = 80, date_arrival = NOW() WHERE id = ids_free[2];
    PERFORM transfers_handle_transfers(ARRAY[loc_multiverse]);

    FOR got IN SELECT * FROM players WHERE id = ANY(ids) LOOP
        IF got.id_club IS DISTINCT FROM id_club_test OR got.date_bid_end IS NOT NULL OR got.transfer_price IS NOT NULL THEN
            RAISE EXCEPTION 'FAIL: the sale of a player did not end (without a status: %)', got.id = ids[1];
        END IF;
    END LOOP;
    IF (SELECT date_bid_end FROM players WHERE id = ids_free[2]) < NOW() THEN
        RAISE EXCEPTION 'FAIL: a player without a club did not get a new date on the market';
    END IF;
    IF (SELECT date_retire FROM players WHERE id = ids_free[1]) IS NULL THEN
        RAISE EXCEPTION 'FAIL: the player without motivation did not retire';
    END IF;
END $$;

SELECT 'PASS: sales without bids' AS result;

ROLLBACK;
