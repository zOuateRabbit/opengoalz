-- Counts the players of a club again when one joins or leaves it. The retired ones
-- (coach, scout) don't count. When a player retires and stays at the club, it is
-- trigger_players_handle_retire that counts.
CREATE OR REPLACE FUNCTION public.update_club_number_players_when_id_club_change()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    UPDATE clubs SET
        number_players = (SELECT COUNT(*) FROM players WHERE id_club = clubs.id AND date_retire IS NULL)
    WHERE id = NEW.id_club
    OR (TG_OP = 'UPDATE' AND id = OLD.id_club);

    RETURN NEW;
END;
$function$
;
