-- When a club changes its coach or its scout: history, mails, cost.
-- Naming someone costs 1000. Someone who leaves or dies costs nothing.
CREATE OR REPLACE FUNCTION public.trigger_club_handle_staff_update()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions, pg_temp
AS $function$
DECLARE
    cost_new_staff CONSTANT INTEGER := 1000;
    loc_club TEXT := string_parser(inp_entity_type := 'idClub', inp_id := NEW.id);
    loc_player TEXT;
    rec_change RECORD;
    rec_former RECORD;
BEGIN

    ------ The coach, then the scout, if they have changed
    FOR rec_change IN
        SELECT * FROM (VALUES
            ('Coach', OLD.id_coach, NEW.id_coach),
            ('Scout', OLD.id_scout, NEW.id_scout)
        ) AS changes(staff_role, id_former, id_new)
        WHERE id_former IS DISTINCT FROM id_new
    LOOP

        ------ The former one (doesn't exist any more if the player is being deleted)
        SELECT id, date_death INTO rec_former FROM players WHERE id = rec_change.id_former;
        IF rec_former.id IS NOT NULL THEN
            loc_player := string_parser(inp_entity_type := 'idPlayer', inp_id := rec_former.id);

            -- Still in the staff if they only changed role
            UPDATE players SET
                is_staff = id IN (COALESCE(NEW.id_coach, 0), COALESCE(NEW.id_scout, 0))
            WHERE id = rec_former.id;

            -- A death is already in the history of the player
            IF rec_former.date_death IS NULL THEN
                INSERT INTO players_history (id_player, id_club, description)
                VALUES (rec_former.id, NEW.id,
                    'No longer the ' || LOWER(rec_change.staff_role) || ' of ' || loc_club);
            END IF;

            -- When someone replaces them, the mail below is enough
            IF rec_change.id_new IS NULL THEN
                INSERT INTO mails (id_club_to, sender_role, is_club_info, title, message)
                VALUES (NEW.id, 'Secretary', TRUE,
                    CASE WHEN rec_former.date_death IS NULL
                        THEN rec_change.staff_role || ' Update: ' || loc_player
                        ELSE 'Our ' || LOWER(rec_change.staff_role) || ' has died' END,
                    CASE WHEN rec_former.date_death IS NULL
                        THEN loc_player || ' is no longer the ' || LOWER(rec_change.staff_role) || ' of ' || loc_club || '.'
                        ELSE loc_player || ', the ' || LOWER(rec_change.staff_role) || ' of ' || loc_club || ', has died. We need to find someone else.' END);
            END IF;
        END IF;

        ------ The new one
        IF rec_change.id_new IS NOT NULL THEN
            loc_player := string_parser(inp_entity_type := 'idPlayer', inp_id := rec_change.id_new);

            UPDATE players SET is_staff = TRUE WHERE id = rec_change.id_new;

            INSERT INTO players_history (id_player, id_club, description)
            VALUES (rec_change.id_new, NEW.id,
                'New ' || LOWER(rec_change.staff_role) || ' of ' || loc_club);

            INSERT INTO mails (id_club_to, sender_role, is_club_info, title, message)
            VALUES (NEW.id, 'Secretary', TRUE,
                rec_change.staff_role || ' Update: ' || loc_player,
                loc_player || ' is the new ' || LOWER(rec_change.staff_role) || ' of ' || loc_club
                    || '. You have paid ' || cost_new_staff || ' for the contract.');

            UPDATE clubs SET cash = cash - cost_new_staff WHERE id = NEW.id;
        END IF;

    END LOOP;

    RETURN NEW;
END;
$function$;
