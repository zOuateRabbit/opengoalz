-- Test: weekly finances of a club in debt, and salaries of the staff.
-- Changes nothing: everything is rolled back. Stops at the first failure.
-- Run as supabase_admin:
-- psql -U supabase_admin -v ON_ERROR_STOP=1 -f test_club_finances.sql

BEGIN;

DO $$
DECLARE
    loc_multiverse BIGINT := (SELECT MIN(id) FROM multiverses);
    id_debt BIGINT;
    id_rich BIGINT;
    id_retired BIGINT;
    got RECORD;
BEGIN
    SELECT MIN(id), MAX(id) INTO id_debt, id_rich FROM clubs WHERE username IS NULL AND id_multiverse = loc_multiverse;
    SELECT MIN(id) INTO id_retired FROM players WHERE id_club = id_rich AND username IS NULL AND date_retire IS NULL;

    UPDATE players SET date_retire = NOW() WHERE id = id_retired;
    UPDATE players SET expenses_payed = 0, expenses_missed = 0, expenses_expected = 100 WHERE id_club IN (id_debt, id_rich);
    UPDATE clubs SET revenues_sponsors = 0, expenses_transfers_done = 0, expenses_training_target = 500, expenses_scouts_target = 200,
        cash = CASE WHEN id = id_debt THEN -5000 ELSE 100000 END
    WHERE id IN (id_debt, id_rich);

    PERFORM main_handle_clubs(multiverses) FROM multiverses WHERE id = loc_multiverse;

    ------ In debt: nothing is paid, everything is owed to the players
    SELECT cash, expenses_total, expenses_training_applied AS training, expenses_scouts_applied AS scouts,
        (SELECT COUNT(*) FROM players WHERE id_club = id_debt AND (expenses_payed <> 0 OR expenses_missed <> 100)) AS wrong_players
    INTO got FROM clubs WHERE id = id_debt;
    IF got.cash <> -5000 OR got.expenses_total <> 0 OR got.training <> 0 OR got.scouts <> 0 OR got.wrong_players <> 0 THEN
        RAISE EXCEPTION 'FAIL: club in debt: %', got;
    END IF;

    ------ With cash: the total is what left the club
    SELECT cash, expenses_total, expenses_staff INTO got FROM clubs WHERE id = id_rich;
    IF got.expenses_staff <> 100 OR got.cash + got.expenses_total <> 100000 THEN
        RAISE EXCEPTION 'FAIL: salary of the staff: %', got;
    END IF;
END $$;

SELECT 'PASS: club finances' AS result;

ROLLBACK;
