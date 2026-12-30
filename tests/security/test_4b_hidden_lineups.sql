-- Security test, piece 4b: line-ups hidden until the game starts.
-- Changes nothing: everything is rolled back.
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_4b_hidden_lineups.sql

BEGIN;

INSERT INTO auth.users (id, email, raw_user_meta_data) VALUES
    ('00000000-0000-4000-8000-00000000000a', 'security-a@example.invalid', '{"username": "security_test_a"}');
CREATE TEMP TABLE t AS
    SELECT MIN(id) AS club_a, MAX(id) AS club_b FROM clubs WHERE username IS NULL AND id_multiverse = (SELECT MIN(id) FROM multiverses);
GRANT SELECT ON t TO authenticated;

SET LOCAL session_replication_role = replica;
UPDATE clubs SET username = 'security_test_a' WHERE id = (SELECT club_a FROM t);
UPDATE games_teamcomp SET is_played = (week_number = 1) WHERE season_number = 0 AND id_club IN (SELECT club_a FROM t UNION SELECT club_b FROM t);
SET LOCAL session_replication_role = origin;
INSERT INTO game_orders (id_teamcomp, id_player_out, id_player_in)
SELECT games_teamcomp.id, p.id, p.id FROM games_teamcomp, (SELECT MIN(id) AS id FROM players) p, t
WHERE season_number = 0 AND week_number IN (1, 2) AND id_club IN (club_a, club_b);

SELECT set_config('request.jwt.claims', '{"role": "authenticated", "sub": "00000000-0000-4000-8000-00000000000a"}', TRUE);
SET LOCAL ROLE authenticated;
DO $$
DECLARE
    seen TEXT;
BEGIN
    SELECT string_agg(CASE WHEN id_club = club_a THEN 'a' ELSE 'b' END || week_number, ',' ORDER BY id_club = club_b, week_number) INTO seen
    FROM games_teamcomp, t WHERE season_number = 0 AND week_number IN (1, 2) AND id_club IN (club_a, club_b);
    IF seen IS DISTINCT FROM 'a1,a2,b1' THEN
        RAISE EXCEPTION 'FAIL: A sees the line-ups %, not a1,a2,b1', seen;
    END IF;
    SELECT COUNT(*)::text INTO seen
    FROM game_orders, t WHERE id_teamcomp IN (SELECT id FROM games_teamcomp WHERE season_number = 0 AND id_club IN (club_a, club_b));
    IF seen <> '3' THEN
        RAISE EXCEPTION 'FAIL: A sees % orders, not 3', seen;
    END IF;
    IF EXISTS (SELECT 1 FROM game_orders WHERE id_teamcomp NOT IN (SELECT id FROM games_teamcomp)) THEN
        RAISE EXCEPTION 'FAIL: A sees the orders of a hidden line-up';
    END IF;
END $$;
RESET ROLE;

SELECT 'PASS: piece 4b, hidden line-ups' AS result;

ROLLBACK;
