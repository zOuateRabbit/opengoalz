-- Test: the scores follow the stats of a player, who is saved only once.
-- Changes nothing: everything is rolled back. Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_player_scores.sql

BEGIN;

CREATE TEMP TABLE p AS
    SELECT id, coef_coach, coef_scout FROM players
    WHERE id_multiverse = (SELECT MIN(id) FROM multiverses) AND date_death IS NULL
    ORDER BY id LIMIT 200;

-- The short formula of the best score gives the same as the detailed one
DO $$
DECLARE
    difference FLOAT8;
BEGIN
    SELECT MAX(ABS(players_calculate_player_best_weight(stats) - (
        SELECT MAX(total) FROM (
            SELECT (SELECT SUM(w) FROM UNNEST(players_calculate_player_weight(stats, pos)) AS w) AS total
            FROM GENERATE_SERIES(1, 14) AS pos) AS positions))) INTO difference
    FROM (
        -- Real players, then one for each stat alone
        SELECT ARRAY[keeper, defense, passes, playmaking, winger, scoring, freekick, motivation, form, experience, 100, stamina]::real[] AS stats
        FROM players WHERE id IN (SELECT id FROM p)
        UNION ALL
        SELECT ARRAY(SELECT CASE WHEN i = stat THEN 100 ELSE 0 END FROM GENERATE_SERIES(1, 12) AS i)::real[]
        FROM GENERATE_SERIES(1, 7) AS stat
    ) AS all_stats;
    IF difference > 0.001 THEN
        RAISE EXCEPTION 'FAIL: the best score is % away from the detailed one', difference;
    END IF;
END $$;

DO $$
DECLARE
    id_new BIGINT;
    saved BIGINT;
    wrong BIGINT;
BEGIN
    saved := pg_stat_get_xact_tuples_updated('players'::regclass);
    UPDATE players SET scoring = id % 100, motivation = id % 90, loyalty = id % 80, communication = id % 70
    WHERE id IN (SELECT id FROM p);
    saved := pg_stat_get_xact_tuples_updated('players'::regclass) - saved;
    IF saved <> 200 THEN
        RAISE EXCEPTION 'FAIL: 200 players changed, but % saved', saved;
    END IF;

    ---- A new player has his scores too
    id_new := players_create_player(
        inp_id_multiverse := (SELECT MIN(id) FROM multiverses), inp_id_club := NULL::bigint,
        inp_id_country := (SELECT MIN(id_country) FROM clubs), inp_age := 25, inp_shirt_number := 9);

    SELECT COUNT(*) INTO wrong FROM players
    WHERE (id IN (SELECT id FROM p) OR id = id_new) AND (
        performance_score_real = 0
        OR ABS(performance_score_real - players_calculate_player_best_weight(
            ARRAY[keeper, defense, passes, playmaking, winger, scoring, freekick, motivation, form, experience, 100, stamina])) > 0.001
        OR ABS(performance_score_theoretical - players_calculate_player_best_weight(
            ARRAY[keeper, defense, passes, playmaking, winger, scoring, freekick, 100, 100, experience, 100, 100])) > 0.001
        OR coef_coach <> FLOOR((loyalty + 2 * leadership + 2 * discipline + 2 * communication + 2 * composure + teamwork) / 10)
        OR coef_scout <> FLOOR((2 * loyalty + leadership + discipline + 3 * communication + 2 * composure + teamwork) / 10)
    );
    IF wrong > 0 THEN
        RAISE EXCEPTION 'FAIL: % players with wrong scores', wrong;
    END IF;

    ---- Target salary: with the coach and scout values from before the change
    SELECT COUNT(*) INTO wrong FROM players JOIN p USING (id) JOIN multiverses ON multiverses.id = players.id_multiverse
    WHERE ABS(players.expenses_target - FLOOR(50 + calculate_age(multiverses.speed, date_birth)
        + GREATEST(keeper, defense, playmaking, passes, winger, scoring, freekick) / 2
        + (keeper + defense + passes + playmaking + winger + scoring + freekick) / 4
        + (p.coef_coach + p.coef_scout) / 2)) > 0;
    IF wrong > 0 THEN
        RAISE EXCEPTION 'FAIL: % players with a wrong target salary', wrong;
    END IF;
END $$;

SELECT 'PASS: player scores' AS result;

ROLLBACK;
