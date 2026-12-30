-- Checks the values when a user updates a club directly from the app.
--
-- Which clubs and which columns: see the policies and the grants
-- (sql/migrations/20261230_security_3_clubs_players.sql).
-- The game loop and the functions of the game run as postgres: not checked.
CREATE OR REPLACE FUNCTION public.trigger_clubs_check_user_update()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = public, extensions, pg_temp
AS $function$
BEGIN

    ------ Taking over a club: only a free one
    IF NEW.username IS DISTINCT FROM OLD.username THEN
        IF OLD.username IS NOT NULL THEN
            RAISE EXCEPTION 'This club already belongs to a user';
        END IF;
    ELSIF NEW.id_country IS DISTINCT FROM OLD.id_country THEN
        RAISE EXCEPTION 'The country can only be chosen when taking over a club';
    END IF;

    ------ Name
    IF NEW.name IS DISTINCT FROM OLD.name THEN
        NEW.name := TRIM(NEW.name);
        IF COALESCE(LENGTH(NEW.name), 0) NOT BETWEEN 3 AND 40 THEN
            RAISE EXCEPTION 'The name of the club must have between 3 and 40 characters';
        END IF;
    END IF;

    ------ Expenses: a huge number would crash the game loop (it computes 3 * target)
    IF NEW.expenses_training_target IS DISTINCT FROM OLD.expenses_training_target
    AND NEW.expenses_training_target NOT BETWEEN 0 AND 10000000 THEN
        RAISE EXCEPTION 'The training expenses must be between 0 and 10 000 000';
    END IF;

    ------ Coach and scout: retired players of the club
    IF NEW.id_coach IS NOT NULL AND NEW.id_coach IS DISTINCT FROM OLD.id_coach
    AND NOT EXISTS (
        SELECT 1 FROM players
        WHERE id = NEW.id_coach AND id_club = NEW.id AND date_retire IS NOT NULL AND date_death IS NULL
    ) THEN
        RAISE EXCEPTION 'The coach must be a retired player of the club';
    END IF;
    IF NEW.id_scout IS NOT NULL AND NEW.id_scout IS DISTINCT FROM OLD.id_scout
    AND NOT EXISTS (
        SELECT 1 FROM players
        WHERE id = NEW.id_scout AND id_club = NEW.id AND date_retire IS NOT NULL AND date_death IS NULL
    ) THEN
        RAISE EXCEPTION 'The scout must be a retired player of the club';
    END IF;

    RETURN NEW;
END;
$function$;

CREATE OR REPLACE TRIGGER clubs_check_user_update_trigger
BEFORE UPDATE ON public.clubs
FOR EACH ROW WHEN (current_user = 'authenticated')
EXECUTE FUNCTION public.trigger_clubs_check_user_update();
