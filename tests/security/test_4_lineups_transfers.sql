-- Security test, piece 4: line-ups, orders, favorite and poached players, bids, offers.
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin (it must be able to switch to the other roles):
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_4_lineups_transfers.sql

BEGIN;

------ Users A and B with a club each, club_c is free
INSERT INTO auth.users (id, email, raw_user_meta_data) VALUES
    ('00000000-0000-4000-8000-00000000000a', 'security-a@example.invalid', '{"username": "security_test_a"}'),
    ('00000000-0000-4000-8000-00000000000b', 'security-b@example.invalid', '{"username": "security_test_b"}');

CREATE TEMP TABLE t (key TEXT PRIMARY KEY, id BIGINT);
GRANT SELECT ON t TO authenticated;
INSERT INTO t
SELECT 'club_' || chr(96 + rn::int), id FROM (
    SELECT id, ROW_NUMBER() OVER (ORDER BY id) AS rn
    FROM clubs WHERE username IS NULL AND id_multiverse = (SELECT MIN(id) FROM multiverses)
) c WHERE rn <= 3;
INSERT INTO t
SELECT 'player_' || right(t.key, 1) || rn, p.id
FROM t JOIN LATERAL (
    SELECT id, ROW_NUMBER() OVER (ORDER BY id) AS rn
    FROM players WHERE id_club = t.id AND username IS NULL AND date_retire IS NULL
) p ON rn <= 3
WHERE t.key LIKE 'club_%';
INSERT INTO t
SELECT 'lineup_' || right(t.key, 1) || rn, l.id
FROM t JOIN LATERAL (
    SELECT id, ROW_NUMBER() OVER (ORDER BY week_number) AS rn
    FROM games_teamcomp WHERE id_club = t.id AND season_number = 0
) l ON rn <= 2
WHERE t.key LIKE 'club_%';

SET LOCAL session_replication_role = replica;
UPDATE clubs SET username = 'security_test_a' WHERE id = (SELECT id FROM t WHERE key = 'club_a');
UPDATE clubs SET username = 'security_test_b' WHERE id = (SELECT id FROM t WHERE key = 'club_b');
UPDATE games_teamcomp SET is_played = FALSE WHERE id IN (SELECT id FROM t WHERE key LIKE 'lineup_%');
UPDATE games_teamcomp SET is_played = TRUE WHERE id = (SELECT id FROM t WHERE key = 'lineup_a2');
-- A embodies c1 (free) and c2 (still in club_c)
UPDATE players SET username = 'security_test_a', id_club = NULL WHERE id = (SELECT id FROM t WHERE key = 'player_c1');
UPDATE players SET username = 'security_test_a' WHERE id = (SELECT id FROM t WHERE key = 'player_c2');
SET LOCAL session_replication_role = origin;

WITH o AS (
    INSERT INTO game_orders (id_teamcomp, id_player_out, id_player_in)
    SELECT id, (SELECT id FROM t WHERE key = 'player_a1'), (SELECT id FROM t WHERE key = 'player_a2')
    FROM t WHERE key IN ('lineup_a1', 'lineup_a2') RETURNING id, id_teamcomp)
INSERT INTO t SELECT replace(t.key, 'lineup', 'order'), o.id FROM o JOIN t ON t.id = o.id_teamcomp AND t.key LIKE 'lineup_%';
WITH o AS (
    INSERT INTO players_favorite (id_club, id_player) VALUES ((SELECT id FROM t WHERE key = 'club_a'), (SELECT id FROM t WHERE key = 'player_b1')) RETURNING id)
INSERT INTO t SELECT 'favorite_a', id FROM o;
WITH o AS (
    INSERT INTO players_poaching (id_club, id_player, investment_target) VALUES ((SELECT id FROM t WHERE key = 'club_a'), (SELECT id FROM t WHERE key = 'player_b1'), 100) RETURNING id)
INSERT INTO t SELECT 'poaching_a', id FROM o;
-- Offers of club_b: 1 to refuse, 2 to accept, 3 expired, 4 to the player who has a club
WITH o AS (
    INSERT INTO transfers_embodied_players_offers (id_player, id_club, expenses_offered, date_limit, comment_for_club) VALUES
        ((SELECT id FROM t WHERE key = 'player_c1'), (SELECT id FROM t WHERE key = 'club_b'), 100, NULL, '1'),
        ((SELECT id FROM t WHERE key = 'player_c1'), (SELECT id FROM t WHERE key = 'club_b'), 100, NOW() + INTERVAL '1 day', '2'),
        ((SELECT id FROM t WHERE key = 'player_c1'), (SELECT id FROM t WHERE key = 'club_b'), 100, NOW() - INTERVAL '1 day', '3'),
        ((SELECT id FROM t WHERE key = 'player_c2'), (SELECT id FROM t WHERE key = 'club_b'), 100, NULL, '4')
    RETURNING id, comment_for_club)
INSERT INTO t SELECT 'offer_' || comment_for_club, id FROM o;

------ {name} is replaced by the id
CREATE FUNCTION pg_temp.run_as(who TEXT, command TEXT) RETURNS INTEGER LANGUAGE plpgsql AS $$
DECLARE
    item RECORD;
    nb_rows INTEGER;
BEGIN
    FOR item IN SELECT * FROM t LOOP
        command := replace(command, '{' || item.key || '}', item.id::text);
    END LOOP;
    PERFORM set_config('request.jwt.claims', format('{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000%s"}', who), TRUE);
    EXECUTE command;
    GET DIAGNOSTICS nb_rows = ROW_COUNT;
    RETURN nb_rows;
END $$;

------ Everything that must be refused: an error, or no row changed
CREATE TEMP TABLE attempts (n SERIAL, who TEXT, command TEXT);
GRANT SELECT ON attempts TO authenticated;
INSERT INTO attempts (who, command) VALUES
    -- Line-ups
    ('b', 'UPDATE games_teamcomp SET idgoalkeeper = NULL WHERE id = {lineup_a1}'),
    ('b', 'UPDATE games_teamcomp SET name = ''Hacked'' WHERE id = {lineup_a1}'),
    ('b', 'UPDATE games_teamcomp SET name = ''Free'' WHERE id = {lineup_c1}'),
    ('a', 'UPDATE games_teamcomp SET idgoalkeeper = {player_a1} WHERE id = {lineup_a2}'), -- Played
    ('a', 'SELECT teamcomp_copy_previous({lineup_a2}, -999)'),
    ('a', 'UPDATE games_teamcomp SET is_played = TRUE WHERE id = {lineup_a1}'),
    ('a', 'UPDATE games_teamcomp SET id_club = {club_b} WHERE id = {lineup_a1}'),
    ('a', 'UPDATE games_teamcomp SET error = NULL WHERE id = {lineup_a1}'),
    ('a', 'DELETE FROM games_teamcomp WHERE id = {lineup_a1}'),
    ('a', 'INSERT INTO games_teamcomp (id_club, week_number, season_number) VALUES ({club_a}, 1, 1)'),
    -- Orders
    ('b', 'DELETE FROM game_orders WHERE id = {order_a1}'),
    ('b', 'INSERT INTO game_orders (id_teamcomp, id_player_out, id_player_in) VALUES ({lineup_a1}, {player_a1}, {player_a2})'),
    ('a', 'INSERT INTO game_orders (id_teamcomp, id_player_out, id_player_in) VALUES ({lineup_a2}, {player_a1}, {player_a2})'),
    ('a', 'INSERT INTO game_orders (id_teamcomp, id_player_out, id_player_in, minute_real) VALUES ({lineup_a1}, {player_a1}, {player_a2}, 5)'),
    ('a', 'DELETE FROM game_orders WHERE id = {order_a2}'),
    ('a', 'UPDATE game_orders SET minute = 5 WHERE id = {order_a1}'),
    -- Favorite players
    ('b', 'UPDATE players_favorite SET notes = ''Hacked'' WHERE id = {favorite_a}'),
    ('b', 'DELETE FROM players_favorite WHERE id = {favorite_a}'),
    ('b', 'INSERT INTO players_favorite (id_club, id_player) VALUES ({club_a}, {player_c1})'),
    ('b', 'INSERT INTO players_favorite (id_club, id_player) VALUES (NULL, {player_c1})'),
    ('a', 'UPDATE players_favorite SET id_club = {club_b} WHERE id = {favorite_a}'),
    ('a', 'UPDATE players_favorite SET id = 999999999 WHERE id = {favorite_a}'),
    -- Poached players
    ('b', 'UPDATE players_poaching SET investment_target = 0, to_delete = TRUE WHERE id = {poaching_a}'),
    ('b', 'INSERT INTO players_poaching (id_club, id_player, investment_target) VALUES ({club_a}, {player_c1}, 100)'),
    ('a', 'UPDATE players_poaching SET affinity = 100 WHERE id = {poaching_a}'),
    ('a', 'UPDATE players_poaching SET lis_affinity = ''{100}'' WHERE id = {poaching_a}'),
    ('a', 'UPDATE players_poaching SET id = 999999999 WHERE id = {poaching_a}'),
    ('a', 'UPDATE players_poaching SET investment_target = -100 WHERE id = {poaching_a}'),
    ('a', 'UPDATE players_poaching SET investment_target = 1000001 WHERE id = {poaching_a}'),
    ('a', 'UPDATE players_poaching SET max_price = 99 WHERE id = {poaching_a}'),
    ('a', 'UPDATE players_poaching SET max_price = 2000000000 WHERE id = {poaching_a}'),
    ('a', 'INSERT INTO players_poaching (id_club, id_player, investment_target) VALUES ({club_a}, {player_b2}, -100)'),
    ('a', 'INSERT INTO players_poaching (id_club, id_player, investment_target, affinity) VALUES ({club_a}, {player_b2}, 100, 100)'),
    ('a', 'DELETE FROM players_poaching WHERE id = {poaching_a}'),
    -- Bids: only through the function
    ('a', 'INSERT INTO transfers_bids (amount, id_club, id_player, name_club) VALUES (100, {club_a}, {player_b1}, ''A'')'),
    ('a', 'UPDATE transfers_bids SET amount = 1'),
    ('a', 'DELETE FROM transfers_bids'),
    -- Offers
    ('b', 'UPDATE transfers_embodied_players_offers SET is_accepted = TRUE WHERE id = {offer_2}'),
    ('b', 'INSERT INTO transfers_embodied_players_offers (id_player, id_club, expenses_offered) VALUES ({player_c1}, {club_b}, 1)'),
    ('b', 'DELETE FROM transfers_embodied_players_offers WHERE id = {offer_2}'),
    ('a', 'UPDATE transfers_embodied_players_offers SET expenses_offered = 30000 WHERE id = {offer_2}'),
    ('a', 'UPDATE transfers_embodied_players_offers SET is_accepted = NULL WHERE id = {offer_2}'),
    ('a', 'UPDATE transfers_embodied_players_offers SET is_accepted = TRUE WHERE id = {offer_3}'), -- Expired
    ('a', 'UPDATE transfers_embodied_players_offers SET is_accepted = TRUE WHERE id = {offer_4}'); -- Has a club

SET LOCAL ROLE authenticated;
DO $$
DECLARE
    attempt RECORD;
    nb_rows INTEGER;
BEGIN
    FOR attempt IN SELECT * FROM attempts ORDER BY n LOOP
        BEGIN
            nb_rows := pg_temp.run_as(attempt.who, attempt.command);
        EXCEPTION WHEN insufficient_privilege OR raise_exception THEN
            nb_rows := 0;
        END;
        IF nb_rows <> 0 THEN
            RAISE EXCEPTION USING ERRCODE = 'assert_failure',
                MESSAGE = format('FAIL: %s could run: %s', attempt.who, attempt.command);
        END IF;
    END LOOP;

    ---- B does not see who A follows
    IF pg_temp.run_as('b', 'SELECT 1 FROM players_favorite WHERE id_club = {club_a}') <> 0
    OR pg_temp.run_as('b', 'SELECT 1 FROM players_poaching WHERE id_club = {club_a}') <> 0 THEN
        RAISE EXCEPTION USING ERRCODE = 'assert_failure', MESSAGE = 'FAIL: B sees the players followed by A';
    END IF;
END $$;

------ What the app does must work: exactly one row each
DO $$
DECLARE
    item RECORD;
    nb_rows INTEGER;
BEGIN
    FOR item IN SELECT * FROM (VALUES
        (1, 'a', 'UPDATE games_teamcomp SET idgoalkeeper = {player_a1} WHERE id = {lineup_a1}'),
        (2, 'a', 'UPDATE games_teamcomp SET idgoalkeeper = NULL WHERE id = {lineup_a1}'),
        (3, 'a', 'UPDATE games_teamcomp SET name = ''My team'', description = ''Attack'' WHERE id = {lineup_a1}'),
        (4, 'a', 'SELECT teamcomp_copy_previous({lineup_a1}, 0, 2)'),
        (5, 'a', 'INSERT INTO game_orders (id_teamcomp, id_player_out, id_player_in, minute, condition) VALUES ({lineup_a1}, {player_a1}, {player_a2}, 60, NULL)'),
        (6, 'a', 'DELETE FROM game_orders WHERE id_teamcomp = {lineup_a1} AND minute = 60'),
        (7, 'a', 'SELECT 1 FROM players_favorite WHERE id_club = {club_a}'),
        (8, 'a', 'UPDATE players_favorite SET id = {favorite_a}, notes = ''Good'', date_delete = NULL WHERE id = {favorite_a}'),
        (9, 'a', 'INSERT INTO players_favorite (id_club, id_player, notes) VALUES ({club_a}, {player_b2}, ''New'')'),
        (10, 'a', 'DELETE FROM players_favorite WHERE id = {favorite_a}'),
        (11, 'a', 'SELECT 1 FROM players_poaching WHERE id_club = {club_a}'),
        (12, 'a', 'UPDATE players_poaching SET id = {poaching_a}, notes = ''Good'', investment_target = 500, max_price = 1000 WHERE id = {poaching_a}'),
        (13, 'a', 'UPDATE players_poaching SET max_price = NULL WHERE id = {poaching_a}'),
        (14, 'a', 'INSERT INTO players_poaching (id_club, id_player, investment_target, max_price) VALUES ({club_a}, {player_b2}, 100, NULL)'),
        (15, 'a', 'UPDATE players_poaching SET to_delete = TRUE, investment_target = 0 WHERE id = {poaching_a}'),
        (16, 'b', 'SELECT 1 FROM transfers_embodied_players_offers WHERE id = {offer_1}'),
        (17, 'a', 'UPDATE transfers_embodied_players_offers SET is_accepted = FALSE WHERE id = {offer_1}'),
        (18, 'a', 'UPDATE transfers_embodied_players_offers SET is_accepted = TRUE WHERE id = {offer_2}')
    ) AS s(n, who, command) ORDER BY n LOOP
        nb_rows := pg_temp.run_as(item.who, item.command);
        IF nb_rows <> 1 THEN
            RAISE EXCEPTION 'FAIL: % rows instead of 1: %', nb_rows, item.command;
        END IF;
    END LOOP;

    IF (SELECT id_club FROM players WHERE id = (SELECT id FROM t WHERE key = 'player_c1')) IS DISTINCT FROM (SELECT id FROM t WHERE key = 'club_b') THEN
        RAISE EXCEPTION 'FAIL: the accepted offer did not move the player';
    END IF;

    ---- An answer is final
    IF pg_temp.run_as('a', 'UPDATE transfers_embodied_players_offers SET is_accepted = TRUE WHERE id = {offer_1}') <> 0 THEN
        RAISE EXCEPTION USING ERRCODE = 'assert_failure', MESSAGE = 'FAIL: a refused offer was accepted';
    END IF;
END $$;
RESET ROLE;

------ The game: not restricted, and the notes of the club stay in the club
SELECT set_config('request.jwt.claims', '', TRUE);
SET LOCAL ROLE postgres;
UPDATE players SET notes = 'Secret', notes_small = 'ST' WHERE id = (SELECT id FROM t WHERE key = 'player_a3');
UPDATE players SET id_club = id_club, motivation = motivation WHERE id = (SELECT id FROM t WHERE key = 'player_a3');
DO $$
BEGIN
    IF (SELECT notes FROM players WHERE id = (SELECT id FROM t WHERE key = 'player_a3')) <> 'Secret' THEN
        RAISE EXCEPTION 'FAIL: notes cleared without a transfer';
    END IF;
    UPDATE players SET id_club = (SELECT id FROM t WHERE key = 'club_b') WHERE id = (SELECT id FROM t WHERE key = 'player_a3');
    IF (SELECT notes || notes_small FROM players WHERE id = (SELECT id FROM t WHERE key = 'player_a3')) <> '' THEN
        RAISE EXCEPTION 'FAIL: the notes followed the player to his new club';
    END IF;
END $$;
UPDATE players_poaching SET affinity = 50, investment_weekly = investment_weekly || investment_target WHERE id = (SELECT id FROM t WHERE key = 'poaching_a');
RESET ROLE;

SELECT 'PASS: piece 4, line-ups and transfers' AS result;

ROLLBACK;
