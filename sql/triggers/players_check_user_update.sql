-- Checks the values when a user updates a player directly from the app.
--
-- Manager of the club: sale, shirt number, missed expenses, training, notes.
-- User who embodies the player: end of the contract, their own note (user_notes).
--
-- Which players and which columns: see the policies and the grants
-- (sql/migrations/20261230_security_3_clubs_players.sql).
-- The game loop and the functions of the game run as postgres: not checked.
CREATE OR REPLACE FUNCTION public.trigger_players_check_user_update()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = public, extensions, pg_temp
AS $function$
DECLARE
    is_manager boolean := EXISTS (SELECT 1 FROM clubs WHERE id = OLD.id_club AND username = my_username());
    is_embodying boolean := COALESCE(OLD.username = my_username(), FALSE);
BEGIN

    ------ Only for the manager of the club
    IF NOT is_manager AND (
        (NEW.date_bid_end, NEW.transfer_price, NEW.transfer_status, NEW.shirt_number, NEW.expenses_missed_to_pay_in_priority,
            NEW.training_coef, NEW.notes, NEW.notes_small)
        IS DISTINCT FROM
        (OLD.date_bid_end, OLD.transfer_price, OLD.transfer_status, OLD.shirt_number, OLD.expenses_missed_to_pay_in_priority,
            OLD.training_coef, OLD.notes, OLD.notes_small)
    ) THEN
        RAISE EXCEPTION 'Only the manager of the club can do this' USING ERRCODE = 'insufficient_privilege';
    END IF;

    ------ Note of the user who embodies the player
    IF NEW.user_notes IS DISTINCT FROM OLD.user_notes AND NOT is_embodying THEN
        RAISE EXCEPTION 'Only the user who embodies the player can change this note' USING ERRCODE = 'insufficient_privilege';
    END IF;

    ------ End of the contract: only for the user who embodies the player, and only now
    IF NEW.date_end_contract IS DISTINCT FROM OLD.date_end_contract THEN
        IF NOT is_embodying THEN
            RAISE EXCEPTION 'Only the user who embodies the player can end the contract' USING ERRCODE = 'insufficient_privilege';
        END IF;
        IF OLD.id_club IS NULL OR OLD.date_end_contract IS NULL THEN
            RAISE EXCEPTION 'This player has no contract to end';
        END IF;
        NEW.date_end_contract := LEAST(OLD.date_end_contract, NOW()); -- The date sent is not used
    END IF;

    ------ Sale
    IF (NEW.date_bid_end, NEW.transfer_price, NEW.transfer_status)
        IS DISTINCT FROM (OLD.date_bid_end, OLD.transfer_price, OLD.transfer_status) THEN

        IF EXISTS (SELECT 1 FROM transfers_bids WHERE id_player = OLD.id) THEN
            RAISE EXCEPTION 'A club has already placed a bid: the sale cannot be changed any more';
        END IF;

        ---- The player wants to leave: the manager cannot keep him
        IF OLD.transfer_status = 'Asked to leave' AND OLD.date_bid_end IS NOT NULL THEN
            RAISE EXCEPTION 'This player asked to leave: his departure cannot be cancelled or changed';
        END IF;

        ---- Sale cancelled
        IF NEW.date_bid_end IS NULL THEN
            NEW.transfer_price := OLD.transfer_price;
            NEW.transfer_status := OLD.transfer_status;

        ---- Put for sale, or fired if nobody bids
        ELSE
            IF NEW.date_bid_end <= NOW() OR NEW.date_bid_end > NOW() + INTERVAL '1 year' THEN
                RAISE EXCEPTION 'The end of the sale must be in the future, and within a year';
            END IF;
            IF NEW.transfer_status IS NULL OR NEW.transfer_status NOT IN ('Transfered', 'Fired') THEN
                RAISE EXCEPTION 'A player can only be sold or fired';
            END IF;
            IF NEW.transfer_price IS NULL OR NEW.transfer_price < 100 THEN
                RAISE EXCEPTION 'The price cannot be lower than 100';
            END IF;
        END IF;
    END IF;

    ------ Missed expenses to pay
    IF NEW.expenses_missed_to_pay_in_priority IS DISTINCT FROM OLD.expenses_missed_to_pay_in_priority
    AND NEW.expenses_missed_to_pay_in_priority NOT BETWEEN 0 AND OLD.expenses_missed THEN
        RAISE EXCEPTION 'The amount must be between 0 and the missed expenses (%)', OLD.expenses_missed;
    END IF;

    ------ Training: 7 numbers (a wrong list would crash the game loop)
    IF NEW.training_coef IS DISTINCT FROM OLD.training_coef
    AND (
        array_ndims(NEW.training_coef) IS DISTINCT FROM 1
        OR array_lower(NEW.training_coef, 1) <> 1
        OR array_length(NEW.training_coef, 1) <> 7
        OR EXISTS (SELECT 1 FROM UNNEST(NEW.training_coef) AS coef WHERE coef IS NULL OR coef NOT BETWEEN 0 AND 1000)
    ) THEN
        RAISE EXCEPTION 'The training must be 7 numbers between 0 and 1000';
    END IF;

    ------ Notes of the club (the length of the other ones is checked by the table)
    IF NEW.notes IS DISTINCT FROM OLD.notes AND LENGTH(NEW.notes) > 10000 THEN
        RAISE EXCEPTION 'The notes cannot be longer than 10 000 characters';
    END IF;

    RETURN NEW;
END;
$function$;

CREATE OR REPLACE TRIGGER players_check_user_update_trigger
BEFORE UPDATE ON public.players
FOR EACH ROW WHEN (current_user = 'authenticated')
EXECUTE FUNCTION public.trigger_players_check_user_update();
