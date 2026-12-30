-- Test: an unhappy player asks to leave; the right poaching club bids, and pays.
-- Changes nothing: everything is rolled back. Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_players_leaving.sql

BEGIN;

CREATE TEMP TABLE c AS
    SELECT id, ROW_NUMBER() OVER (ORDER BY id) AS n FROM clubs
    WHERE id_multiverse = (SELECT MIN(id) FROM multiverses) AND username IS NULL ORDER BY id LIMIT 6;
-- Another multiverse: a user can poach any player
INSERT INTO c SELECT MIN(id), 7 FROM clubs WHERE id_multiverse = (SELECT MAX(id) FROM multiverses);
UPDATE clubs SET cash = CASE WHEN id = (SELECT id FROM c WHERE n = 5) THEN 50 ELSE 10000 END, expenses_transfers_expected = 0, scouts_weight = 7000
WHERE id IN (SELECT id FROM c);

-- One player of club 1, so unhappy that he leaves for sure
CREATE TEMP TABLE p AS SELECT MIN(id) AS id FROM players WHERE id_club = (SELECT id FROM c WHERE n = 1) AND username IS NULL AND date_retire IS NULL;
DELETE FROM players_poaching WHERE id_player = (SELECT id FROM p);
UPDATE players SET date_bid_end = NULL, motivation = -1000 WHERE id = (SELECT id FROM p);

INSERT INTO players_poaching (id_club, id_player, investment_target, max_price, to_delete)
SELECT c.id, p.id, 0, v.max_price, v.to_delete
FROM p, c JOIN (VALUES
    (2, 3000, FALSE), -- The one that must bid
    (3, NULL, FALSE), -- No max price
    (4, 9000, TRUE),  -- Poaching stopped
    (5, 9000, FALSE), -- Not enough cash
    (6, 2000, FALSE), -- Lower max price
    (7, 9000, FALSE)  -- Other multiverse
) AS v(n, max_price, to_delete) ON v.n = c.n;

DO $$
DECLARE
    rec_multiverse RECORD;
    got RECORD;
BEGIN
    SELECT * INTO rec_multiverse FROM multiverses WHERE id = (SELECT MIN(id) FROM multiverses);
    PERFORM main_handle_players(rec_multiverse);

    SELECT date_bid_end, transfer_status, transfer_price, motivation INTO got FROM players WHERE id = (SELECT id FROM p);
    IF got.date_bid_end IS NULL OR got.transfer_status IS DISTINCT FROM 'Asked to leave' OR got.transfer_price <> 100 THEN
        RAISE EXCEPTION 'FAIL: the player did not ask to leave: %', got;
    END IF;
    IF EXISTS (SELECT 1 FROM players WHERE id_multiverse = rec_multiverse.id AND date_death IS NULL
        AND LEAST(motivation, form, stamina) < 0 OR GREATEST(motivation, form, stamina) > 100) THEN
        RAISE EXCEPTION 'FAIL: motivation, form or stamina out of 0-100';
    END IF;
    SELECT COUNT(*) AS bids, MIN(b.id_club) AS id_club, MIN(b.amount) AS amount INTO got
    FROM transfers_bids b WHERE b.id_player = (SELECT id FROM p);
    IF got IS DISTINCT FROM ROW(1::bigint, (SELECT id FROM c WHERE n = 2), 100::bigint) THEN
        RAISE EXCEPTION 'FAIL: expected one bid of 100 by the club %, got %', (SELECT id FROM c WHERE n = 2), got;
    END IF;
    SELECT cash, expenses_transfers_expected AS expected INTO got FROM clubs WHERE id = (SELECT id FROM c WHERE n = 2);
    IF got.cash <> 9900 OR got.expected <> 100 THEN
        RAISE EXCEPTION 'FAIL: cash of the bidder after the bid: %', got;
    END IF;
    IF EXISTS (SELECT 1 FROM clubs WHERE id IN (SELECT id FROM c WHERE n IN (3, 4, 6, 7)) AND cash <> 10000) THEN
        RAISE EXCEPTION 'FAIL: the cash of another club changed';
    END IF;
END $$;

SELECT 'PASS: players leaving, poaching bid' AS result;

ROLLBACK;
