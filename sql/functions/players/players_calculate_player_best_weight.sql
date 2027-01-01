-- Score of a player at their best position.
--
-- Same result as the highest total of players_calculate_player_weight() over the
-- 14 positions, about 40 times faster: each line below is the sum of the
-- coefficients of a position over the 7 zones of the team. If the coefficients
-- change there, change them here too (tests/test_player_scores.sql checks it).
--
-- inp_player_stats: keeper, defense, passes, playmaking, winger, scoring,
-- freekick (not used), motivation, form, experience, then not used
CREATE OR REPLACE FUNCTION public.players_calculate_player_best_weight(inp_player_stats real[])
 RETURNS double precision
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
DECLARE
    keeper float8 := inp_player_stats[1];
    defense float8 := inp_player_stats[2];
    passes float8 := inp_player_stats[3];
    playmaking float8 := inp_player_stats[4];
    winger float8 := inp_player_stats[5];
    scoring float8 := inp_player_stats[6];
BEGIN
    RETURN GREATEST(
        0,
        0.5 * keeper + 0.2 * defense + 0.2 * passes + 0.1 * playmaking,                 -- Keeper
        0.4 * defense + 0.2 * passes + 0.1 * playmaking + 0.25 * winger + 0.05 * scoring, -- Left and right backs
        0.5 * defense + 0.3 * passes + 0.1 * playmaking + 0.05 * winger + 0.05 * scoring, -- Left and right centre backs
        0.5 * defense + 0.3 * passes + 0.1 * playmaking + 0.1 * scoring,                -- Centre back
        0.2 * defense + 0.2 * passes + 0.2 * playmaking + 0.2 * winger + 0.2 * scoring, -- Wingers
        0.2 * defense + 0.3 * passes + 0.3 * playmaking + 0.1 * winger + 0.1 * scoring, -- Left and right midfielders
        0.2 * defense + 0.4 * passes + 0.3 * playmaking + 0.1 * scoring,                -- Central midfielder
        0.1 * defense + 0.2 * passes + 0.2 * playmaking + 0.1 * winger + 0.4 * scoring, -- Left and right strikers
        0.1 * defense + 0.2 * passes + 0.2 * playmaking + 0.2 * winger + 0.3 * scoring  -- Central striker
    ) * (1 + (inp_player_stats[8] + inp_player_stats[9] + inp_player_stats[10]) / 300.0);
END;
$function$
;
