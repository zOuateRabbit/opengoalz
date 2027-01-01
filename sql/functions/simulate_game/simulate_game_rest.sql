-- Energy that the 21 players of a club get back between two periods: more with a
-- good stamina.
CREATE OR REPLACE FUNCTION public.simulate_game_rest(
    inp_matrix_player_stats real[], -- 21 players x 12 stats: stamina is the 11th, energy the 12th
    inp_energy numeric)
 RETURNS real[]
 LANGUAGE plpgsql
AS $function$
BEGIN
    FOR I IN 1..21 LOOP
        inp_matrix_player_stats[I][12] := LEAST(100,
            inp_matrix_player_stats[I][12] + inp_energy * (1.0 + inp_matrix_player_stats[I][11] / 100.0));
    END LOOP;
    RETURN inp_matrix_player_stats;
END;
$function$
;
