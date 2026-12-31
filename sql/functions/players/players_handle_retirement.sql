-- Every week, a player of a club may retire: 1% chance at 35 years old, 3% at 37,
-- 6% at 40 (age - 34). They stay at the club, where they can be named coach or scout.
--
-- In a club without a manager, they take the empty place of coach or scout (if the
-- club can pay the 1000), or they leave. A youngster replaces them in the squad.
--
-- Embodied players are not concerned: their user decides.
CREATE OR REPLACE FUNCTION public.players_handle_retirement(inp_multiverse record)
RETURNS void
LANGUAGE plpgsql
AS $function$
DECLARE
    rec_player RECORD;
    id_youngster BIGINT;
BEGIN

    FOR rec_player IN (
        SELECT players.id, players.id_club, players.id_country, players.shirt_number,
            player_get_full_name(players.id) AS full_name,
            clubs.username AS club_username, clubs.cash AS club_cash, clubs.id_coach, clubs.id_scout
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

        ------ History, mails and line-ups: see trigger_players_handle_retire
        UPDATE players SET
            date_retire = inp_multiverse.date_handling,
            shirt_number = NULL
        WHERE id = rec_player.id;

        CONTINUE WHEN rec_player.club_username IS NOT NULL;

        ------ Club without a manager. The club is read again: two players can retire the same week
        SELECT cash, id_coach, id_scout INTO rec_player.club_cash, rec_player.id_coach, rec_player.id_scout
        FROM clubs WHERE id = rec_player.id_club;

        IF rec_player.id_coach IS NULL AND rec_player.club_cash >= 1000 THEN
            UPDATE clubs SET id_coach = rec_player.id WHERE id = rec_player.id_club;
        ELSIF rec_player.id_scout IS NULL AND rec_player.club_cash >= 1000 THEN
            UPDATE clubs SET id_scout = rec_player.id WHERE id = rec_player.id_club;
        ELSE
            UPDATE players SET id_club = NULL, expenses_payed = 0 WHERE id = rec_player.id;
        END IF;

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

    END LOOP;

END;
$function$;

ALTER FUNCTION public.players_handle_retirement(record) OWNER TO postgres;
REVOKE EXECUTE ON FUNCTION public.players_handle_retirement(record) FROM PUBLIC, anon, authenticated;
