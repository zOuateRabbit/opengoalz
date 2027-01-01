-- One minute of one club: weights of the team, and energy of its players.
-- Stores the weights of each player in game_player_stats_all.
CREATE OR REPLACE FUNCTION public.simulate_game_team_minute(
    inp_id_game bigint,
    inp_is_left boolean,
    inp_array_players_id bigint[],
    inp_array_substitutes integer[],
    inp_position_weights real[], -- From simulate_game_position_weights
    inp_period integer,
    inp_minute integer,
    INOUT matrix_player_stats real[], -- 21 players x 12 stats: stamina is the 11th, energy the 12th
    OUT team_weights real[])
 LANGUAGE plpgsql
AS $function$
DECLARE
    array_player_weights float4[7]; -- {LeftDefense, CentralDefense, RightDefense, MidField, LeftAttack, CentralAttack, RightAttack}
    energy_coef float4;
    index_player int;
BEGIN

    team_weights := '{100,100,100,100,100,100,100}';

    ---- Loop through the 14 available positions of a game
    FOR I IN 1..14 LOOP

        ---- Player at the position I
        index_player := inp_array_substitutes[I];
        CONTINUE WHEN inp_array_players_id[index_player] IS NULL;

        ---- Add the weights of the player, with the energy left, to the ones of the team
        energy_coef := matrix_player_stats[index_player][12] / 100.0;
        FOR J IN 1..7 LOOP
            array_player_weights[J] := inp_position_weights[I][J] * energy_coef;
            team_weights[J] := team_weights[J] + array_player_weights[J];
        END LOOP;

        INSERT INTO game_player_stats_all (id_game, id_player, position, period, minute, is_left_club_player, weights, sum_weights)
        VALUES (
            inp_id_game, inp_array_players_id[index_player], I, inp_period, inp_minute, inp_is_left,
            array_player_weights,
            (SELECT SUM(val) FROM unnest(array_player_weights) AS val)
        );

        ---- Reduce energy
        matrix_player_stats[index_player][12] := GREATEST(0,
            matrix_player_stats[index_player][12] - 1 + matrix_player_stats[index_player][11] / 200.0);

    END LOOP;

END;
$function$
;
