-- Substitutions of one club at this minute: the orders of its manager, or for a
-- club without a manager, its tired players.
-- Returns which player is at each slot. rec_game comes from simulate_game_main.
CREATE OR REPLACE FUNCTION public.simulate_game_team_substitutions(
    rec_game RECORD,
    inp_is_left boolean,
    inp_array_players_id bigint[],
    inp_array_substitutes integer[],
    inp_matrix_player_stats real[],
    inp_period integer,
    inp_minute integer,
    inp_date_start_period timestamp without time zone,
    inp_score integer) -- Goal difference, from the side of the club
 RETURNS integer[]
 LANGUAGE plpgsql
AS $function$
DECLARE
    loc_id_club bigint := CASE WHEN inp_is_left THEN rec_game.id_club_left ELSE rec_game.id_club_right END;
BEGIN

    IF (CASE WHEN inp_is_left THEN rec_game.username_club_left ELSE rec_game.username_club_right END) IS NOT NULL THEN
        RETURN simulate_game_handle_orders(
            inp_id_game := rec_game.id,
            inp_id_club := loc_id_club,
            inp_id_teamcomp := CASE WHEN inp_is_left THEN rec_game.id_teamcomp_club_left ELSE rec_game.id_teamcomp_club_right END,
            inp_array_players_id := inp_array_players_id,
            inp_array_substitutes := inp_array_substitutes,
            inp_period := inp_period,
            inp_minute := inp_minute,
            inp_date_start_period := inp_date_start_period,
            inp_score := inp_score);

    ELSIF inp_period = 2 AND inp_minute IN (60, 70, 80) THEN
        RETURN simulate_game_bot_substitutions(
            inp_id_game := rec_game.id,
            inp_id_club := loc_id_club,
            inp_array_players_id := inp_array_players_id,
            inp_array_substitutes := inp_array_substitutes,
            inp_matrix_player_stats := inp_matrix_player_stats,
            inp_period := inp_period,
            inp_minute := inp_minute,
            inp_date_start_period := inp_date_start_period);
    END IF;

    RETURN inp_array_substitutes;
END;
$function$
;
