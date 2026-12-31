-- DROP FUNCTION public.simulate_game_bot_substitutions(int8, int8, _int8, _int4, _float4, int4, int4, timestamp);

-- Substitutions of the clubs without a manager: they have no orders, so the most
-- tired players are replaced, at most 2 at a time, if someone on the bench is
-- better than them at that moment. Never the goalkeeper.
--
-- Called at a few minutes of the second half (see simulate_game_main).
-- inp_array_substitutes: see simulate_game_handle_orders
CREATE OR REPLACE FUNCTION public.simulate_game_bot_substitutions(
    inp_id_game bigint,
    inp_id_club bigint,
    inp_array_players_id bigint[],
    inp_array_substitutes integer[],
    inp_matrix_player_stats real[], -- 21 players x 12 stats, energy is the last one
    inp_period integer,
    inp_minute integer,
    inp_date_start_period timestamp without time zone)
 RETURNS integer[]
 LANGUAGE plpgsql
AS $function$
DECLARE
    max_substitutions CONSTANT integer := 5;
    max_at_a_time CONSTANT integer := 2;
    energy_tired CONSTANT real := 50;
    loc_left integer; -- Substitutions the club can still make now
    tired RECORD;
    loc_slot_in integer;
    loc_index_in integer;
BEGIN
    loc_left := LEAST(max_at_a_time, max_substitutions - (
        SELECT COUNT(*) FROM generate_series(15, 21) AS slot WHERE inp_array_substitutes[slot] IS NULL));

    FOR tired IN
        SELECT slot, inp_array_substitutes[slot] AS index_player
        FROM generate_series(2, 14) AS slot -- Not the goalkeeper
        WHERE inp_array_players_id[inp_array_substitutes[slot]] IS NOT NULL
        AND inp_matrix_player_stats[inp_array_substitutes[slot]][12] < energy_tired
        ORDER BY inp_matrix_player_stats[inp_array_substitutes[slot]][12]
    LOOP
        EXIT WHEN loc_left <= 0;

        ------ The best player at this position now: the tired one, or one of the bench
        SELECT slot INTO loc_slot_in
        FROM unnest(ARRAY[tired.slot, 15, 16, 17, 18, 19, 20, 21]) AS slot
        CROSS JOIN LATERAL (SELECT inp_array_substitutes[slot] AS index_player) AS player
        CROSS JOIN LATERAL (
            SELECT SUM(weight) * inp_matrix_player_stats[player.index_player][12] / 100.0 AS total
            FROM unnest(players_calculate_player_weight(
                ARRAY(SELECT inp_matrix_player_stats[player.index_player][stat]
                    FROM generate_series(1, 12) AS stat ORDER BY stat),
                tired.slot)) AS weight
        ) AS strength
        WHERE inp_array_players_id[player.index_player] IS NOT NULL
        ORDER BY strength.total DESC NULLS LAST
        LIMIT 1;

        CONTINUE WHEN loc_slot_in = tired.slot;

        loc_index_in := inp_array_substitutes[loc_slot_in];
        inp_array_substitutes[tired.slot] := loc_index_in;
        inp_array_substitutes[loc_slot_in] := NULL;
        loc_left := loc_left - 1;

        INSERT INTO game_events (id_game, id_club, event_type, id_player, id_player2, game_period, game_minute, date_event)
        VALUES (inp_id_game, inp_id_club, 'substitution',
            inp_array_players_id[loc_index_in], inp_array_players_id[tired.index_player],
            inp_period, inp_minute, inp_date_start_period + INTERVAL '1 minute' * inp_minute);
    END LOOP;

    RETURN inp_array_substitutes;
END;
$function$
;
