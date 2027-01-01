-- Test: unpaid salaries lower the motivation, also below a full week.
-- Changes nothing: everything is rolled back. Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_unpaid_salary.sql

BEGIN;

-- Five groups of 300 players, all the same except for their unpaid salary. The
-- weekly change is partly random: only the average of a group can be checked
CREATE TEMP TABLE p AS
    SELECT id, (ROW_NUMBER() OVER (ORDER BY id) - 1) / 300 AS number_group FROM players
    WHERE id_multiverse = (SELECT MIN(id) FROM multiverses)
    AND date_death IS NULL AND date_retire IS NULL AND username IS NULL
    ORDER BY id LIMIT 1500;
CREATE TEMP TABLE groups AS SELECT * FROM (VALUES
    (0, 0, 0.0),     -- All paid
    (1, 50, 2.5),    -- A quarter of a week
    (2, 100, 5.0),   -- Half a week
    (3, 200, 10.0),  -- A week
    (4, 800, 20.0)   -- Four weeks
) AS v(number_group, missed, loss);

DELETE FROM players_poaching WHERE id_player IN (SELECT id FROM p);
UPDATE players SET
    motivation = 60, expenses_expected = 200, expenses_missed = groups.missed,
    date_birth = players_calculate_date_birth(id_multiverse, 20) -- From 30 years old, age lowers it too
FROM p JOIN groups USING (number_group)
WHERE players.id = p.id;

DO $$
DECLARE
    rec_multiverse RECORD;
    got RECORD;
BEGIN
    IF (SELECT COUNT(*) FROM p) <> 1500 THEN
        RAISE EXCEPTION 'Not enough players for this test';
    END IF;

    SELECT * INTO rec_multiverse FROM multiverses WHERE id = (SELECT MIN(id) FROM multiverses);
    PERFORM main_handle_players(rec_multiverse);

    -- From 60, a player who is paid gains 3 on average: 2 (random) + (70 - 60) / 10
    FOR got IN
        SELECT groups.missed, groups.loss, ROUND((63 - AVG(players.motivation))::numeric, 1) AS real_loss
        FROM p JOIN groups USING (number_group) JOIN players ON players.id = p.id
        GROUP BY groups.missed, groups.loss ORDER BY groups.missed
    LOOP
        RAISE NOTICE '% unpaid of 200: loses % (expected %)', got.missed, got.real_loss, got.loss;
        -- 4 times the normal spread of the average of 300 players
        IF ABS(got.real_loss - got.loss) > 1.4 THEN
            RAISE EXCEPTION 'FAIL: % unpaid of 200: loses %, expected %', got.missed, got.real_loss, got.loss;
        END IF;
    END LOOP;
END $$;

SELECT 'PASS: unpaid salary' AS result;

ROLLBACK;
