-- DROP FUNCTION public.simulate_game_handle_orders(int8, int8, int8, _int8, _int4, int4, int4, timestamp, int4);

-- Plays the substitutions ordered by the manager of a club, for one minute of a game.
--
-- inp_array_substitutes: which player (index in inp_array_players_id) is at each
-- of the 21 slots: 14 positions, then the 7 of the bench. The slot of a substitute
-- who came on becomes NULL: the empty ones of the bench are the substitutions made,
-- and a player who went off is not in the array anymore, so he can't come back.
--
-- An order that is not possible is skipped, and the reason stored in game_orders.error.
CREATE OR REPLACE FUNCTION public.simulate_game_handle_orders(
    inp_id_game bigint,
    inp_id_club bigint,
    inp_id_teamcomp bigint,
    inp_array_players_id bigint[],
    inp_array_substitutes integer[],
    inp_period integer,
    inp_minute integer,
    inp_date_start_period timestamp without time zone,
    inp_score integer) -- Goal difference, from the side of the club
 RETURNS integer[]
 LANGUAGE plpgsql
AS $function$
DECLARE
    max_substitutions CONSTANT integer := 5;
    -- In the extra time of a period, the clock stays at its last minute: an order
    -- for the 46th minute waits for the second half
    loc_clock integer := LEAST(inp_minute, (ARRAY[45, 90, 105, 120])[inp_period]);
    game_order RECORD;
    slot_out integer; -- Position of the player who goes off
    slot_in integer; -- Slot on the bench of the player who comes on
    loc_error text;
BEGIN
    FOR game_order IN
        SELECT * FROM game_orders
        WHERE id_teamcomp = inp_id_teamcomp
        AND minute_real IS NULL
        AND error IS NULL
        AND COALESCE(minute, 0) <= loc_clock
        -- +1: winning by 1 or more, -1: losing by 1 or more, 0: draw
        AND CASE
            WHEN condition > 0 THEN inp_score >= condition
            WHEN condition < 0 THEN inp_score <= condition
            WHEN condition = 0 THEN inp_score = 0
            ELSE TRUE END
        ORDER BY minute NULLS FIRST, id
    LOOP
        slot_out := (SELECT slot FROM generate_series(1, 14) AS slot
            WHERE inp_array_players_id[inp_array_substitutes[slot]] = game_order.id_player_out);
        slot_in := (SELECT slot FROM generate_series(15, 21) AS slot
            WHERE inp_array_players_id[inp_array_substitutes[slot]] = game_order.id_player_in);

        loc_error := CASE
            WHEN slot_out IS NULL THEN 'The player to replace was not on the pitch'
            WHEN slot_in IS NULL THEN 'The player to bring on was not on the bench'
            WHEN (SELECT COUNT(*) FROM generate_series(15, 21) AS slot
                WHERE inp_array_substitutes[slot] IS NULL) >= max_substitutions
                THEN 'The ' || max_substitutions || ' substitutions were already made'
        END;

        IF loc_error IS NULL THEN
            inp_array_substitutes[slot_out] := inp_array_substitutes[slot_in];
            inp_array_substitutes[slot_in] := NULL;
            UPDATE game_orders SET minute_real = inp_minute WHERE id = game_order.id;
        ELSE
            UPDATE game_orders SET error = loc_error WHERE id = game_order.id;
        END IF;

        INSERT INTO game_events (id_game, id_club, event_type, id_player, id_player2, game_period, game_minute, date_event)
        VALUES (inp_id_game, inp_id_club,
            CASE WHEN loc_error IS NULL THEN 'substitution' ELSE 'order error' END,
            game_order.id_player_in, game_order.id_player_out,
            inp_period, inp_minute, inp_date_start_period + INTERVAL '1 minute' * inp_minute);
    END LOOP;

    RETURN inp_array_substitutes;
END;
$function$
;
