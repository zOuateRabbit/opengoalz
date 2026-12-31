-- Every week, a player of a club may retire: 1% chance at 35 years old, 3% at 37,
-- 6% at 40 (age - 34). They stay at the club, where they can be named coach or scout.
--
-- In a club without a manager, a youngster replaces them in the squad. They take the
-- empty place of coach or scout as soon as the club has the 1000 it costs (it saves up,
-- see main_handle_clubs). They leave when there is no place left, or after a season.
--
-- Embodied players are not concerned: their user decides.
CREATE OR REPLACE FUNCTION public.players_handle_retirement(inp_multiverse record)
RETURNS void
LANGUAGE plpgsql
AS $function$
DECLARE
    cost_new_staff CONSTANT INTEGER := 1000; -- Paid by trigger_club_handle_staff_update
    rec_player RECORD;
    rec_club RECORD;
    id_youngster BIGINT;
    id_new_staff BIGINT;
BEGIN

    ------ Players who retire this week
    FOR rec_player IN (
        SELECT players.id, players.id_club, players.id_country, players.shirt_number,
            player_get_full_name(players.id) AS full_name, clubs.username AS club_username
        FROM players
        JOIN clubs ON clubs.id = players.id_club
        WHERE players.id_multiverse = inp_multiverse.id
        AND players.username IS NULL
        AND players.date_retire IS NULL
        AND players.date_death IS NULL
        AND players.date_bid_end IS NULL -- Not for players on the market
        AND players.id_game_currently_playing IS NULL
        AND random() < (FLOOR(calculate_age(inp_multiverse.speed, players.date_birth, inp_multiverse.date_handling)) - 34) / 100.0
    ) LOOP

        ---- History, mails and line-ups: see trigger_players_handle_retire
        UPDATE players SET
            date_retire = inp_multiverse.date_handling,
            shirt_number = NULL
        WHERE id = rec_player.id;

        ---- Club without a manager: a youngster replaces the player
        IF rec_player.club_username IS NULL THEN
            id_youngster := players_create_player(
                inp_id_multiverse := inp_multiverse.id,
                inp_id_club := rec_player.id_club,
                inp_id_country := rec_player.id_country,
                inp_age := 15 + RANDOM() * 5,
                inp_shirt_number := rec_player.shirt_number,
                inp_notes := 'New player replacing ' || rec_player.full_name,
                inp_stats_better_player := 1.0);

            INSERT INTO clubs_history (id_club, description)
            VALUES (rec_player.id_club,
                string_parser(inp_entity_type := 'idPlayer', inp_id := id_youngster) || ' joined the squad to replace '
                || string_parser(inp_entity_type := 'idPlayer', inp_id := rec_player.id) || ', who has retired');
        END IF;

    END LOOP;

    ------ Clubs without a manager: name the best retired player, coach first
    FOR rec_club IN (
        SELECT id, id_coach, id_scout, cash FROM clubs
        WHERE id_multiverse = inp_multiverse.id AND username IS NULL
        AND (id_coach IS NULL OR id_scout IS NULL) AND cash >= cost_new_staff
    ) LOOP

        IF rec_club.id_coach IS NULL THEN
            SELECT id INTO id_new_staff FROM players
            WHERE id_club = rec_club.id AND username IS NULL AND date_retire IS NOT NULL AND date_death IS NULL
            AND date_bid_end IS NULL AND NOT is_staff
            ORDER BY coef_coach DESC, id LIMIT 1;

            CONTINUE WHEN id_new_staff IS NULL;
            UPDATE clubs SET id_coach = id_new_staff WHERE id = rec_club.id;
            rec_club.cash := rec_club.cash - cost_new_staff;
        END IF;

        IF rec_club.id_scout IS NULL AND rec_club.cash >= cost_new_staff THEN
            SELECT id INTO id_new_staff FROM players
            WHERE id_club = rec_club.id AND username IS NULL AND date_retire IS NOT NULL AND date_death IS NULL
            AND date_bid_end IS NULL AND NOT is_staff
            ORDER BY coef_scout DESC, id LIMIT 1;

            CONTINUE WHEN id_new_staff IS NULL;
            UPDATE clubs SET id_scout = id_new_staff WHERE id = rec_club.id;
        END IF;

    END LOOP;

    ------ Clubs without a manager: the retired players who are not needed leave
    UPDATE players SET
        id_club = NULL, expenses_payed = 0, expenses_missed = 0
    FROM clubs
    WHERE clubs.id = players.id_club
    AND clubs.id_multiverse = inp_multiverse.id
    AND clubs.username IS NULL
    AND players.username IS NULL
    AND players.date_retire IS NOT NULL
    AND players.date_bid_end IS NULL
    AND players.id IS DISTINCT FROM clubs.id_coach
    AND players.id IS DISTINCT FROM clubs.id_scout
    AND (
        (clubs.id_coach IS NOT NULL AND clubs.id_scout IS NOT NULL)
        OR players.date_retire <= inp_multiverse.date_handling - INTERVAL '14 weeks' / inp_multiverse.speed
    );

END;
$function$;

ALTER FUNCTION public.players_handle_retirement(record) OWNER TO postgres;
REVOKE EXECUTE ON FUNCTION public.players_handle_retirement(record) FROM PUBLIC, anon, authenticated;
