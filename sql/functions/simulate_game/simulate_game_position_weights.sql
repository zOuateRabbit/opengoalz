-- Weights of the players on the pitch of one club, without their energy:
-- 14 positions x 7 (LeftDefense, CentralDefense, RightDefense, MidField, LeftAttack, CentralAttack, RightAttack).
-- They only change with a substitution: no need to calculate them every minute.
CREATE OR REPLACE FUNCTION public.simulate_game_position_weights(
    inp_array_players_id bigint[],
    inp_array_substitutes integer[],
    inp_matrix_player_stats real[])
 RETURNS real[]
 LANGUAGE plpgsql
AS $function$
DECLARE
    position_weights float4[14][7] := array_fill(0::float4, ARRAY[14, 7]);
    array_player_stats float4[12]; -- {keeper, defense, passes, playmaking, winger, scoring, freekick, motivation, form, experience, stamina, energy}
    array_player_weights float4[7];
    index_player int;
BEGIN

    FOR I IN 1..14 LOOP
        index_player := inp_array_substitutes[I];
        CONTINUE WHEN inp_array_players_id[index_player] IS NULL;

        FOR J IN 1..12 LOOP
            array_player_stats[J] := inp_matrix_player_stats[index_player][J];
        END LOOP;
        array_player_weights := players_calculate_player_weight(array_player_stats, I);
        FOR J IN 1..7 LOOP
            position_weights[I][J] := array_player_weights[J];
        END LOOP;
    END LOOP;

    RETURN position_weights;
END;
$function$
;
