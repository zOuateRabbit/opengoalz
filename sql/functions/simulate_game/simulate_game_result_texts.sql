-- Title and message of the mails to both clubs after a game. Changes nothing.
-- rec_game comes from simulate_game_set_is_played.
CREATE OR REPLACE FUNCTION public.simulate_game_result_texts(
    rec_game RECORD,
    OUT text_title_winner TEXT,
    OUT text_title_loser TEXT,
    OUT text_message_winner TEXT,
    OUT text_message_loser TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    tmp_text1 TEXT;
    barrage TEXT; -- 2 or 3: which barrage ends with this game
    barrage_rank TEXT; -- 2nd or 3rd
BEGIN

    ------ Start of the texts, for every game
    tmp_text1 := rec_game.text_score_game || ' in ' ||  rec_game.game_presentation || ' against ';
    text_title_winner := rec_game.overall_text || CASE
            WHEN rec_game.score_cumul_with_penalty_left = rec_game.score_cumul_with_penalty_right THEN ' Draw '
            ELSE 'Victory ' END || tmp_text1 || string_parser(inp_entity_type := 'idClub', inp_id := rec_game.id_club_overall_loser);
    text_title_loser := rec_game.overall_text || CASE
            WHEN rec_game.score_cumul_with_penalty_left = rec_game.score_cumul_with_penalty_right THEN ' Draw '
            ELSE 'Defeat ' END || tmp_text1 || string_parser(inp_entity_type := 'idClub', inp_id := rec_game.id_club_overall_winner);
    text_message_winner := text_title_winner || ' for the game: ' || rec_game.game_description;
    text_message_loser := text_title_loser || ' for the game: ' || rec_game.game_description;

    ------ End of the texts, for specific games
    ---- International cup games (1st place game)
    IF rec_game.id_games_description = 14 THEN
        text_title_winner := text_title_winner || ': International Cup Victory';
        text_title_loser := text_title_loser || ': 2nd Place in International Cup';
        text_message_winner := text_message_winner || '. This great victory in the International Cup means that we are the champions of the competition. Congratulations to you and all the players, we made it !';
        text_message_loser := text_message_loser || '. This defeat in the International Cup means that we are the 2nd of the competition. It''s a disappointment but we''ll come back stronger next season, I''m sure we can make it !';

    ---- 3rd and 5th place games of the international cups
    ELSIF rec_game.id_games_description IN (15, 16) THEN
        text_title_winner := text_title_winner || ': Victory in ' || rec_game.cup_game_name;
        text_title_loser := text_title_loser || ': Defeat in ' || rec_game.cup_game_name;
        text_message_winner := text_message_winner || '. This is a great victory in the ' || rec_game.cup_game_name || ' ! Next season let''s try to make it to the very top !';
        text_message_loser := text_message_loser || '. Sad defeat in the ' || rec_game.cup_game_name || ' ... It''s a disappointment but we''ll come back stronger next season, I''m sure we can make it !';

    ---- First legs of the barrage 1 (week 11), then between its loser and the 5th of the upper league (week 13)
    ELSIF rec_game.id_games_description IN (211, 213) THEN
        IF rec_game.score_diff = 0 THEN
            text_title_winner := text_title_winner || ': Leg 1 Draw';
            text_title_loser := text_title_loser || ': Leg 1 Draw';
            text_message_winner := text_message_winner || '. The first leg of the barrage ended in a draw, nothing is lost, we can still make it in the second leg, let''s go !';
            text_message_loser := text_message_loser || '. The first leg of the barrage ended in a draw, nothing is lost, we can still make it in the second leg, let''s go !';
        ELSE
            text_title_winner := text_title_winner || ': Leg 1 Victory';
            text_title_loser := text_title_loser || ': Leg 1 Defeat';
            text_message_winner := text_message_winner || '. Great victory in the first leg of the barrage, we are so close to promotion, keep the team focused !';
            text_message_loser := text_message_loser || '. Unfortunately we have lost the first leg of the barrage. Nothing is lost, we can still make it in the second leg, let''s go !';
        END IF;

    ---- Return game of the barrage 1 (week 12, between firsts of opposite leagues)
    ELSIF rec_game.id_games_description = 212 THEN
        text_title_winner := text_title_winner || ': promotion to ' || string_parser(inp_entity_type := 'idLeague', inp_id := rec_game.id_league);
        text_title_loser := text_title_loser || ': no direct promotion to ' || string_parser(inp_entity_type := 'idLeague', inp_id := rec_game.id_league);
        text_message_winner := text_message_winner || '. This overall victory means that we will be playing in the upper league ' || string_parser(inp_entity_type := 'idLeague', inp_id := rec_game.id_league) || ' next season. Congratulations to you and all the players, it''s time to party !';
        text_message_loser := text_message_loser || '. This overall defeat means that we will have to play another barrage against the 5th of the upper league ' || string_parser(inp_entity_type := 'idLeague', inp_id := rec_game.id_league) || ' in order to take his place. We can do it, let''s go !';

    ---- Last games of the barrages 2 and 3 (week 14): the left club is from the upper league
    ELSIF rec_game.id_games_description IN (214, 332) THEN
        barrage := CASE WHEN rec_game.id_games_description = 214 THEN '2' ELSE '3' END;
        barrage_rank := CASE WHEN rec_game.id_games_description = 214 THEN '2nd' ELSE '3rd' END;
        -- Left club won: both clubs stay in their league
        IF rec_game.score_diff > 0 THEN
            text_title_winner := text_title_winner || ': BARRAGE' || barrage || ' Victory => We avoided relegation';
            text_title_loser := text_title_loser || ': BARRAGE' || barrage || ' Defeat => We failed to get promoted';
            text_message_winner := text_message_winner || '. This overall victory in the ' || barrage_rank || ' barrage means that we avoided relegation in a lower league. Congratulations to you and all the players, what a relief !';
            text_message_loser := text_message_loser || '. This overall defeat in the ' || barrage_rank || ' barrage means that we failed to get promoted to the upper league. It''s a disappointment but we''ll come back stronger next season, I''m sure we can make it !';
        -- Right club won: they swap their places
        ELSE
            text_title_winner := text_title_winner || ': BARRAGE' || barrage || ' Victory => We are promoted !';
            text_title_loser := text_title_loser || ': BARRAGE' || barrage || ' Defeat => We are demoted...';
            text_message_winner := text_message_winner || '. This overall victory in the ' || barrage_rank || ' barrage means that we are promoted to the upper league next season. Congratulations to you and all the players, we made it !';
            text_message_loser := text_message_loser || '. This overall defeat in the ' || barrage_rank || ' barrage means that we are relegated to a lower league. It''s a disappointment but we''ll come back stronger next season, I''m sure we can make it !';
        END IF;

    ---- First games of the barrage 2 (between 2nd and 3rd of opposite leagues)
    ELSIF rec_game.id_games_description IN (311, 312) THEN
        text_title_winner := text_title_winner || ': BARRAGE2 Game1 Victory';
        text_title_loser := text_title_loser || ': BARRAGE2 Game1 Defeat';
        text_message_winner := text_message_winner || '. Great victory in the first game of the barrage2, we are so close to promotion, keep the team focused !';
        text_message_loser := text_message_loser || '. Unfortunately we have lost the first game of the barrage. We won''t go up this season but we can make it next season ! We will play some friendly games for the rest of the interseason, use this time to prepare for the next season and try out new tactics and players !';

    ---- Second game of the barrage 2 between winners of the first games
    ELSIF rec_game.id_games_description = 321 THEN
        text_title_winner := text_title_winner || ': BARRAGE2 Game2 Victory';
        text_title_loser := text_title_loser || ': BARRAGE2 Game2 Defeat';
        text_message_winner := text_message_winner || '. Great victory in the second game of the barrage2, we are so close to promotion, keep the team focused !';
        text_message_loser := text_message_loser || '. Unfortunately we have lost the second game of the barrage2. We won''t go up this season but we can make it next season ! We will play some friendly games for the rest of the interseason, use this time to prepare for the next season and try out new tactics and players !';
    END IF;

END;
$$;
