-- Checks the values when a user changes their favorite or poached players
-- directly from the app (players_favorite, players_poaching).
--
-- Which rows and which columns: see the policies and the grants
-- (sql/migrations/20261230_security_4_lineups_transfers.sql).
-- The game loop and the functions of the game run as postgres: not checked.
CREATE OR REPLACE FUNCTION public.trigger_players_followed_check_user_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path = ''
AS $function$
BEGIN

    ------ The app sends the id in its updates, but it cannot change
    IF TG_OP = 'UPDATE' THEN
        IF NEW.id IS DISTINCT FROM OLD.id THEN
            RAISE EXCEPTION 'The id cannot be changed';
        END IF;
    END IF;

    IF LENGTH(NEW.notes) > 10000 THEN
        RAISE EXCEPTION 'The notes cannot be longer than 10 000 characters';
    END IF;

    ------ Poaching: huge numbers would crash the game loop
    IF TG_TABLE_NAME = 'players_poaching' THEN
        IF NEW.investment_target NOT BETWEEN 0 AND 1000000 THEN
            RAISE EXCEPTION 'The investment must be between 0 and 1 000 000';
        END IF;
        IF NEW.max_price NOT BETWEEN 100 AND 100000000 THEN
            RAISE EXCEPTION 'The max price must be between 100 and 100 000 000';
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;

CREATE OR REPLACE TRIGGER players_favorite_check_user_change_trigger
BEFORE INSERT OR UPDATE ON public.players_favorite
FOR EACH ROW WHEN (current_user = 'authenticated')
EXECUTE FUNCTION public.trigger_players_followed_check_user_change();

CREATE OR REPLACE TRIGGER players_poaching_check_user_change_trigger
BEFORE INSERT OR UPDATE ON public.players_poaching
FOR EACH ROW WHEN (current_user = 'authenticated')
EXECUTE FUNCTION public.trigger_players_followed_check_user_change();
