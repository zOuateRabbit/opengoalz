-- Leagues of the clubs next season, after the last games of the barrages.
-- Nothing for the other games.
-- rec_game comes from simulate_game_set_is_played.
CREATE OR REPLACE FUNCTION public.simulate_game_result_promotions(rec_game RECORD)
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN

    ------ Return game of the barrage 1 (week 12, between firsts of opposite leagues)
    IF rec_game.id_games_description = 212 THEN

        -- Winner of the barrage 1 is promoted to the upper league
        UPDATE clubs SET
            pos_league_next_season = 6,
            id_league_next_season = rec_game.id_league
        WHERE id = rec_game.id_club_overall_winner;

        -- 6th of the upper league is automatically droped down to the league of the winner of barrage 1
        UPDATE clubs SET
            pos_league_next_season = 1,
            id_league_next_season = (SELECT id_league FROM clubs WHERE id = rec_game.id_club_overall_winner)
        WHERE id = (SELECT id FROM clubs WHERE id_league = rec_game.id_league AND pos_league = 6);

        -- Send message to the club going down
        INSERT INTO mails (id_club_to, sender_role, is_season_info, title, message)
        VALUES
            ((SELECT id FROM clubs WHERE id_league = rec_game.id_league AND pos_league = 6), 'Coach', TRUE,
            rec_game.game_presentation || ' of barrage 1 played ==> DEMOTED to ' ||
                string_parser(inp_entity_type := 'idLeague', inp_id := (SELECT id_league FROM clubs WHERE id = rec_game.id_club_overall_winner)),
            string_parser(inp_entity_type := 'idClub', inp_id := rec_game.id_club_overall_winner) || ' won the barrage 1 ' || rec_game.game_presentation || ' against ' || string_parser(inp_entity_type := 'idClub', inp_id := rec_game.id_club_overall_loser) ||
            '. Next season we will play in ' || string_parser(inp_entity_type := 'idLeague', inp_id := (SELECT id_league FROM clubs WHERE id = rec_game.id_club_overall_winner)));

    ------ Last games of the barrages 2 and 3 (week 14): the left club is from the upper league.
    ------ If it won, both clubs stay in their league. Otherwise they swap their places
    ELSIF rec_game.id_games_description IN (214, 332) AND rec_game.score_diff <= 0 THEN

        UPDATE clubs SET
            pos_league_next_season = (SELECT pos_league FROM clubs WHERE id = rec_game.id_club_right),
            id_league_next_season = (SELECT id_league FROM clubs WHERE id = rec_game.id_club_right)
        WHERE id = rec_game.id_club_left;

        UPDATE clubs SET
            pos_league_next_season = (SELECT pos_league FROM clubs WHERE id = rec_game.id_club_left),
            id_league_next_season = (SELECT id_league FROM clubs WHERE id = rec_game.id_club_left)
        WHERE id = rec_game.id_club_right;

    END IF;

END;
$$;
