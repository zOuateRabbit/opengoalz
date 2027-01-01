CREATE OR REPLACE FUNCTION public.simulate_game_set_is_played(
    inp_id_game bigint
) RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    rec_game RECORD; -- Record to store the game data
    texts RECORD; -- Title and message of the mails to the winner and the loser
BEGIN

    ------ Store the game record
    SELECT games.*,
        score_cumul_with_penalty_left - score_cumul_with_penalty_right AS score_diff,
        ---- Game presentation
        CASE
            WHEN is_friendly THEN 'friendly '
            WHEN is_relegation THEN 'relegation '
            WHEN is_cup THEN 'cup '
            WHEN is_league THEN ''
            ELSE 'ERROR '
        END || string_parser(inp_entity_type := 'idGame', inp_id := games.id) || ' of ' || string_parser(inp_entity_type := 'idLeague', inp_id := games.id_league) AS game_presentation,
        ---- Score of the game
        score_left::TEXT || CASE WHEN is_left_forfeit = TRUE THEN 'F' ELSE '' END ||
        CASE WHEN score_penalty_left IS NOT NULL THEN '[' || score_penalty_left || ']' ELSE '' END ||
        '-' ||
        CASE WHEN score_penalty_right IS NOT NULL THEN '[' || score_penalty_right || ']' ELSE '' END ||
        score_right::TEXT || CASE WHEN is_right_forfeit = TRUE THEN 'F' ELSE '' END
        AS text_score_game,
        ---- Overall text (if the game is a return game, display the overall winner etc...)
        CASE
            WHEN is_return_game_id_game_first_round IS NULL THEN
                ''
            ELSE 'Overall '
        END AS overall_text,
        ---- Id of the club who won the overall game
        CASE
            WHEN score_cumul_with_penalty_left > score_cumul_with_penalty_right THEN games.id_club_left
            ELSE games.id_club_right
        END AS id_club_overall_winner,
        ---- Id of the club who lost the overall game
        CASE
            WHEN score_cumul_with_penalty_left > score_cumul_with_penalty_right THEN games.id_club_right
            ELSE games.id_club_left
        END AS id_club_overall_loser,
        ---- Name of the 3rd and 5th place games of the international cups
        CASE
            WHEN games.id_games_description = 15 THEN '3rd Place game of the '
            WHEN games.id_games_description = 16 THEN '5th Place game of the '
        END ||
        CASE
            WHEN leagues.number = 1 THEN 'Champions International Cup'
            WHEN leagues.number = 2 THEN 'Seconds International Cup'
            ELSE 'Thirds International Cup'
        END AS cup_game_name,
        games_description.description AS game_description,
        ROUND(games_description.elo_weight -- Base weight from the type of the game
            * CASE 
                WHEN ABS(score_left-score_right) = 1 THEN 1.0
                WHEN ABS(score_left-score_right) = 2 THEN 1.5
                ELSE (11 + ABS(score_left-score_right)) / 8.0
            END -- Weight multiplier based on the difference of goals
            * (CASE WHEN score_left > score_right THEN 1.0 WHEN score_left < score_right THEN 0.0 ELSE 0.5 END -- Result of the game
            - games.expected_elo_result[array_length(games.expected_elo_result, 1)])) -- Expected result of the game
            AS exchanged_elo_points
    INTO rec_game
    FROM games
    JOIN leagues ON leagues.id = games.id_league
    JOIN games_description ON games_description.id = games.id_games_description
    WHERE games.id = inp_id_game;

    ------ Mails to both clubs, history of the cups, and leagues of next season
    texts := simulate_game_result_texts(rec_game);
    PERFORM simulate_game_result_history(rec_game);
    PERFORM simulate_game_result_promotions(rec_game);

    INSERT INTO mails (id_club_to, sender_role, is_game_result, title, message)
    VALUES
        (rec_game.id_club_overall_winner, 'Coach', TRUE, texts.text_title_winner, texts.text_message_winner),
        (rec_game.id_club_overall_loser, 'Coach', TRUE, texts.text_title_loser, texts.text_message_loser);

    ------ Set the game as played
    UPDATE games SET
        is_playing = FALSE,
        elo_exchanged_points = rec_game.exchanged_elo_points
    WHERE id = rec_game.id;

    ------ Update player to say they are not playing anymore
    UPDATE players SET
        id_game_currently_playing = NULL
    WHERE id_club IN (rec_game.id_club_left, rec_game.id_club_right);

    ------ Insert a new row in the table game_player_stats_best
    WITH ranked_stats AS (
        SELECT *,
               ROW_NUMBER() OVER (PARTITION BY id_player ORDER BY sum_weights DESC) AS rn
        FROM game_player_stats_all
        WHERE id_game = inp_id_game
    )
    INSERT INTO game_player_stats_best (id_game, id_player, is_left_club_player, weights, position, sum_weights, stars)
    SELECT id_game, id_player, is_left_club_player ,weights, position, sum_weights, CEIL(sum_weights / 20)
    FROM ranked_stats
    WHERE rn = 1;

    ------ Delete the old rows in the table game_player_stats_all (stoareg problem)
    DELETE FROM game_player_stats_all WHERE id_game = inp_id_game;

    ------ Update left club
    UPDATE clubs SET
        lis_last_results = lis_last_results || 
            CASE 
                WHEN rec_game.score_diff > 0 THEN 3
                WHEN rec_game.score_diff < 0 THEN 0
                ELSE 1
            END,
        number_fans = CASE
            WHEN rec_game.score_diff > 0 THEN number_fans + 1
            WHEN rec_game.score_diff < 0 THEN number_fans - 1
            ELSE number_fans END,
        elo_points = elo_points + rec_game.exchanged_elo_points
    WHERE id = rec_game.id_club_left;

    ------ Update right club
    UPDATE clubs SET
        lis_last_results = lis_last_results || 
            CASE 
                WHEN rec_game.score_diff > 0 THEN 0
                WHEN rec_game.score_diff < 0 THEN 3
                ELSE 1
            END,
        number_fans = CASE
            WHEN rec_game.score_diff > 0 THEN number_fans - 1
            WHEN rec_game.score_diff < 0 THEN number_fans + 1
            ELSE number_fans END,
        elo_points = elo_points - rec_game.exchanged_elo_points
    WHERE id = rec_game.id_club_right;

    ------ Update the league points for games before week 10
    IF rec_game.week_number <= 10 THEN
        UPDATE clubs SET
            league_points = league_points + 
                CASE 
                    WHEN rec_game.score_diff > 0 THEN 3
                    WHEN rec_game.score_diff < 0 THEN 0
                    ELSE 1
                END,
            league_goals_for = league_goals_for + CASE WHEN rec_game.score_left = -1 THEN 0 ELSE rec_game.score_left END,
            league_goals_against = league_goals_against + CASE WHEN rec_game.score_right = -1 THEN 0 ELSE rec_game.score_right END
        WHERE id = rec_game.id_club_left;

        UPDATE clubs SET
            league_points = league_points + 
                CASE 
                    WHEN rec_game.score_diff > 0 THEN 0
                    WHEN rec_game.score_diff < 0 THEN 3
                    ELSE 1
                END,
            league_goals_for = league_goals_for + CASE WHEN rec_game.score_right = -1 THEN 0 ELSE rec_game.score_right END,
            league_goals_against = league_goals_against + CASE WHEN rec_game.score_left = -1 THEN 0 ELSE rec_game.score_left END
        WHERE id = rec_game.id_club_right;
    END IF;

END;
$$;
