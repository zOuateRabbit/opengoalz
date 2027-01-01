-- Writes the final games of the international cups in the history of both clubs
-- and of their players. Nothing for the other games.
-- rec_game comes from simulate_game_set_is_played.
CREATE OR REPLACE FUNCTION public.simulate_game_result_history(rec_game RECORD)
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    places TEXT[]; -- Places of the winner and of the loser
    text_winner TEXT; -- For the players of the winner
    text_loser TEXT; -- For the players of the loser
BEGIN

    CASE rec_game.id_games_description
        WHEN 14 THEN places := ARRAY['1st', '2nd'];
        WHEN 15 THEN places := ARRAY['3rd', '4th'];
        WHEN 16 THEN places := ARRAY['5th', '6th'];
        ELSE RETURN;
    END CASE;

    ------ Clubs
    INSERT INTO clubs_history (id_club, is_ranking_description, description)
    VALUES
        (rec_game.id_club_overall_winner, TRUE,
            'Season ' || rec_game.season_number || ': Finished ' || places[1] || ' of ' || string_parser(inp_entity_type := 'idLeague', inp_id := rec_game.id_league)),
        (rec_game.id_club_overall_loser, TRUE,
            'Season ' || rec_game.season_number || ': Finished ' || places[2] || ' of ' || string_parser(inp_entity_type := 'idLeague', inp_id := rec_game.id_league));

    ------ Players
    IF rec_game.id_games_description = 14 THEN
        text_winner := 'Victory in International League';
        text_loser := '2nd Place in International League';
    ELSE
        text_winner := 'Victory in ' || rec_game.cup_game_name;
        text_loser := 'Defeat in ' || rec_game.cup_game_name;
    END IF;

    INSERT INTO players_history (id_player, id_club, is_ranking_description, description)
    SELECT
        id, id_club, TRUE,
        'Season ' || rec_game.season_number || ': '
        || CASE WHEN id_club = rec_game.id_club_overall_winner THEN text_winner ELSE text_loser END
        || ' of ' || string_parser(inp_entity_type := 'idLeague', inp_id := rec_game.id_league) || ' with ' || string_parser(inp_entity_type := 'idClub', inp_id := id_club)
    FROM players
    WHERE id_club IN (rec_game.id_club_overall_winner, rec_game.id_club_overall_loser);

END;
$$;
