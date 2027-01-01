-- DROP FUNCTION public.simulate_game_main(int8);

CREATE OR REPLACE FUNCTION public.simulate_game_main(inp_id_game bigint)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
DECLARE
    rec_game RECORD; -- Record of the game
    loc_array_players_id_left int8[21]; -- Array of players id for 21 slots of players
    loc_array_players_id_right int8[21]; -- Array of players id for 21 slots of players
    loc_array_substitutes_left int4[21] := ARRAY[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21]; -- Which player is at each slot (see simulate_game_handle_orders)
    loc_array_substitutes_right int4[21] := ARRAY[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21]; -- Which player is at each slot (see simulate_game_handle_orders)
    loc_matrix_player_stats_left float4[21][12]; -- Matrix to hold player stats [21 players x {keeper, defense, passes, playmaking, winger, scoring, freekick, motivation, form, experience, stamina, energy}]
    loc_matrix_player_stats_right float4[21][12]; -- Matrix to hold player stats [21 players x {keeper, defense, passes, playmaking, winger, scoring, freekick, motivation, form, experience, stamina, energy}]
    loc_array_team_weights_left float4[7]; -- Array for team weights [left defense, central defense, right defense, midfield, left attack, central attack, right attack]
    loc_array_team_weights_right float4[7]; -- Array for team weights [left defense, central defense, right defense, midfield, left attack, central attack, right attack]
    loc_array_substitutes_left_before int4[21]; -- The same, before the substitutions of this minute
    loc_array_substitutes_right_before int4[21];
    loc_position_weights_left float4[14][7]; -- Weights of each position, without the energy (see simulate_game_position_weights)
    loc_position_weights_right float4[14][7];
    loc_period_game int; -- The period of the game (e.g., first half, second half, extra time)
    loc_minute_period_start int; -- The minute where the period starts
    loc_minute_period_end int := 0; -- The minute where the period ends
    loc_minute_period_extra_time int; -- The extra time for the period
    loc_minute_game int; -- The minute of the game
    loc_date_start_period timestamp; -- The date and time of the period
    loc_score_left int := 0; -- The score of the left team
    loc_score_right int := 0; -- The score of the right team
    loc_score_penalty_left int; -- The score of the left team for the penalty shootout
    loc_score_penalty_right int; -- The score of the right team for the penalty shootout
    loc_score_left_previous int := 0; -- The score of the left team previous game
    loc_score_right_previous int := 0; -- The score of the right team with previous game
    minutes_half_time int8 := 45; -- 45
    minutes_extra_time int8 := 15; -- 15
    penalty_number int8; -- The number of penalties
    context game_context; -- Game context
BEGIN
    ------------------------------------------------------------------------------------------------------------------------------------------------
    ------------------------------------------------------------------------------------------------------------------------------------------------
    ------------ Step 1: Get game details and initial checks
    SELECT games.*,
        games_description.elo_weight,
        gtl.id AS id_teamcomp_club_left, 
        gtr.id AS id_teamcomp_club_right,
        cl.name AS name_club_left, cl.username AS username_club_left,
        cr.name AS name_club_right, cr.username AS username_club_right
    INTO rec_game 
    FROM games
    JOIN games_description ON games.id_games_description = games_description.id
    JOIN games_teamcomp gtl ON games.id_club_left = gtl.id_club AND games.season_number = gtl.season_number AND games.week_number = gtl.week_number
    JOIN games_teamcomp gtr ON games.id_club_right = gtr.id_club AND games.season_number = gtr.season_number AND games.week_number = gtr.week_number
    JOIN clubs cl ON games.id_club_left = cl.id
    JOIN clubs cr ON games.id_club_right = cr.id
    WHERE 
        games.id = inp_id_game;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Game [%] does not exist or the teamcomp was not found for the JOIN', inp_id_game;
    ELSIF rec_game.date_end IS NOT NULL THEN
        RAISE EXCEPTION 'Game [%] has already being played', inp_id_game;
    ELSIF rec_game.id_club_left IS NULL THEN
        RAISE EXCEPTION 'Game [%] doesnt have any left club defined', inp_id_game;
    ELSIF rec_game.id_club_right IS NULL THEN
        RAISE EXCEPTION 'Game [%] doesnt have any right club defined', inp_id_game;
    ELSIF rec_game.id_teamcomp_club_left IS NULL THEN
        RAISE EXCEPTION 'Game [%]: Teamcomp not found for club % for season % and week %', inp_id_game, rec_game.id_club_left, rec_game.season_number, rec_game.week_number;
    ELSIF rec_game.id_teamcomp_club_right IS NULL THEN
        RAISE EXCEPTION 'Game [%]: Teamcomp not found for club % for season % and week %', inp_id_game, rec_game.id_club_right, rec_game.season_number, rec_game.week_number;
    END IF;


    ------ Set that the game is_playing
    UPDATE games SET
        is_playing = TRUE
    WHERE id = rec_game.id;

    ------ Update the games teamcomp to say that the game is played
    UPDATE games_teamcomp SET
        is_played = TRUE
    WHERE id IN (rec_game.id_teamcomp_club_left, rec_game.id_teamcomp_club_right);

    ------------------------------------------------------------------------------------------------------------------------------------------------
    ------------------------------------------------------------------------------------------------------------------------------------------------
    ------------ Step 2: Check teamcomps
    ------ Check the line-ups, and repair them if needed
    IF NOT simulate_game_is_teamcomp_valid(rec_game.id_teamcomp_club_left) THEN
        loc_score_left := -1;
    END IF;
    IF NOT simulate_game_is_teamcomp_valid(rec_game.id_teamcomp_club_right) THEN
        loc_score_right := -1;
    END IF;

    ------ If one of the clubs is forfeit
    IF loc_score_left = -1 OR loc_score_right = -1 THEN
        SELECT * INTO loc_score_left, loc_score_right FROM simulate_game_forfeit(rec_game, loc_score_left, loc_score_right);

    ------ If the game needs to be simulated, then set the initial score
    ELSE
        ------------------------------------------------------------------------------------------------------------------------------------------------
        ------------------------------------------------------------------------------------------------------------------------------------------------
        ------------ Step 2: Fetch, calculate and store data in arrays
        ------ Fetch players id of the club for this game
        loc_array_players_id_left := teamcomp_fetch_players_id(inp_id_teamcomp := rec_game.id_teamcomp_club_left);
        loc_array_players_id_right := teamcomp_fetch_players_id(inp_id_teamcomp := rec_game.id_teamcomp_club_right);

            ------ Update player to say they are currently playing a game
        UPDATE players SET
            id_game_currently_playing = rec_game.id,
            id_games_played = id_games_played || rec_game.id
        WHERE id = ANY(loc_array_players_id_left)
           OR id = ANY(loc_array_players_id_right);
        
        ------ Fetch constant player stats matrix [21 players x {keeper, defense, passes, playmaking, winger, scoring, freekick, motivation, form, experience, stamina, energy}]
        loc_matrix_player_stats_left := simulate_game_fetch_player_stats(loc_array_players_id_left);
        loc_matrix_player_stats_right := simulate_game_fetch_player_stats(loc_array_players_id_right);

        ------------------------------------------------------------------------------------------------------------------------------------------------
        ------------------------------------------------------------------------------------------------------------------------------------------------
        ------------ Step 3: Simulate game
        ------ Loop through the periods of the game (e.g., first half, second half, extra time)
        FOR loc_period_game IN 1..4 LOOP

            ---- Set the minute where the period ends
            IF loc_period_game = 1 THEN
                loc_date_start_period := rec_game.date_start; -- Start date of the first period is the start date of the game
                loc_minute_period_start := 0; -- Start minute of the first period
                loc_minute_period_end := loc_minute_period_start + minutes_half_time; -- Start minute of the first period
                loc_minute_period_extra_time := 2 + ROUND(random() * 3); -- Extra time for the period
            ELSEIF loc_period_game = 2 THEN
                loc_date_start_period := loc_date_start_period + (45 + loc_minute_period_extra_time) * INTERVAL '1 minute'; -- Start date of the second period is the start date of the game plus 45 minutes + extra time
                loc_minute_period_start := 45; -- Start minute of the second period
                loc_minute_period_end := loc_minute_period_start + minutes_half_time; -- Start minute of the first period
                loc_minute_period_extra_time := 3 + ROUND(random() * 5); -- Extra time for the period

                ------ The players rest
                loc_matrix_player_stats_left := simulate_game_rest(loc_matrix_player_stats_left, 10.0);
                loc_matrix_player_stats_right := simulate_game_rest(loc_matrix_player_stats_right, 10.0);

            ELSEIF loc_period_game = 3 THEN
                loc_score_left_previous := COALESCE(rec_game.score_previous_left, 0);
                loc_score_right_previous := COALESCE(rec_game.score_previous_right, 0);
                -- Check if the game is over already (e.g., if the game is not a cup game or if the scores are different)
                IF rec_game.is_cup = FALSE THEN
                    EXIT; -- If the game is not a cup game, then exit the loop
                ELSIF (loc_score_left + loc_score_left_previous) <> (loc_score_right + loc_score_right_previous) THEN
                    EXIT; -- If the cup game is not a draw, then exit the loop
                END IF;
                loc_date_start_period := loc_date_start_period + (45 + loc_minute_period_extra_time) * INTERVAL '1 minute'; -- Start date of the first prolongation is the start date of the second half plus 45 minutes + extra time
                loc_minute_period_start := 90; -- Start minute of the first period
                loc_minute_period_end := loc_minute_period_start + minutes_extra_time; -- Start minute of the first period
                loc_minute_period_extra_time := ROUND(random() * 2); -- Extra time for the period

                ------ The players rest
                loc_matrix_player_stats_left := simulate_game_rest(loc_matrix_player_stats_left, 5.0);
                loc_matrix_player_stats_right := simulate_game_rest(loc_matrix_player_stats_right, 5.0);

            ELSE
                loc_date_start_period := loc_date_start_period + (15 + loc_minute_period_extra_time) * INTERVAL '1 minute'; -- Start date of the second prolongation is the start date of the first prolongation plus 15 minutes + extra time
                loc_minute_period_start := 105; -- Start minute of the first period
                loc_minute_period_end := loc_minute_period_start + minutes_extra_time; -- Start minute of the first period
                loc_minute_period_extra_time := 2 + ROUND(random() * 4); -- Extra time for the period

                ------ The players rest
                loc_matrix_player_stats_left := simulate_game_rest(loc_matrix_player_stats_left, 5.0);
                loc_matrix_player_stats_right := simulate_game_rest(loc_matrix_player_stats_right, 5.0);
            END IF;

            ------ Iterate through the minutes of the game to generate the events of the game
            FOR loc_minute_game IN loc_minute_period_start..loc_minute_period_end + loc_minute_period_extra_time LOOP

                ------ Substitutions
                loc_array_substitutes_left_before := loc_array_substitutes_left;
                loc_array_substitutes_right_before := loc_array_substitutes_right;
                loc_array_substitutes_left := simulate_game_team_substitutions(
                    rec_game, TRUE, loc_array_players_id_left, loc_array_substitutes_left, loc_matrix_player_stats_left,
                    loc_period_game, loc_minute_game, loc_date_start_period, loc_score_left - loc_score_right);
                loc_array_substitutes_right := simulate_game_team_substitutions(
                    rec_game, FALSE, loc_array_players_id_right, loc_array_substitutes_right, loc_matrix_player_stats_right,
                    loc_period_game, loc_minute_game, loc_date_start_period, loc_score_right - loc_score_left);

                ------ Weights of the players, again after a substitution
                IF loc_position_weights_left IS NULL OR loc_array_substitutes_left IS DISTINCT FROM loc_array_substitutes_left_before THEN
                    loc_position_weights_left := simulate_game_position_weights(loc_array_players_id_left, loc_array_substitutes_left, loc_matrix_player_stats_left);
                END IF;
                IF loc_position_weights_right IS NULL OR loc_array_substitutes_right IS DISTINCT FROM loc_array_substitutes_right_before THEN
                    loc_position_weights_right := simulate_game_position_weights(loc_array_players_id_right, loc_array_substitutes_right, loc_matrix_player_stats_right);
                END IF;

                ------ Weights of the teams, and energy of the players
                SELECT * INTO loc_matrix_player_stats_left, loc_array_team_weights_left FROM simulate_game_team_minute(
                    rec_game.id, TRUE, loc_array_players_id_left, loc_array_substitutes_left, loc_position_weights_left,
                    loc_period_game, loc_minute_game, loc_matrix_player_stats_left);
                SELECT * INTO loc_matrix_player_stats_right, loc_array_team_weights_right FROM simulate_game_team_minute(
                    rec_game.id, FALSE, loc_array_players_id_right, loc_array_substitutes_right, loc_position_weights_right,
                    loc_period_game, loc_minute_game, loc_matrix_player_stats_right);

                ------ Insert a new row in the game_stats table
                INSERT INTO game_stats (id_game, period, minute, weights_left, weights_right)
                VALUES (rec_game.id, loc_period_game, loc_minute_game, loc_array_team_weights_left, loc_array_team_weights_right);

                ------ Set the game context
                context := ROW(
                    loc_array_players_id_left,
                    loc_array_players_id_right,
                    loc_array_substitutes_left,
                    loc_array_substitutes_right,
                    loc_matrix_player_stats_left,
                    loc_matrix_player_stats_right,
                    loc_array_team_weights_left,
                    loc_array_team_weights_right,
                    loc_period_game,
                    loc_minute_game,
                    loc_date_start_period
                )::game_context;

                ------ Simulate a minute of the game and update the scores
                SELECT simulate_game_minute.loc_score_left, simulate_game_minute.loc_score_right
                INTO loc_score_left, loc_score_right
                FROM simulate_game_minute(
                    rec_game := rec_game,
                    context := context,
                    inp_score_left := loc_score_left,
                    inp_score_right := loc_score_right
                );

            END LOOP; -- End loop on the minutes of the game

            -- If the game went to extra time and the scores are still equal, then simulate a penalty shootout
            IF loc_period_game = 4
            AND rec_game.is_cup IS TRUE
            AND (loc_score_left + loc_score_left_previous) = (loc_score_right + loc_score_right_previous) THEN
                -- Simulate a penalty shootout
                penalty_number := 1; -- Initialize the loop counter
                loc_score_penalty_left := 0; -- Initialize the score of the left team for the penalty shootout
                loc_score_penalty_right := 0; -- Initialize the score of the right team for the penalty shootout
                WHILE penalty_number <= 5 OR loc_score_penalty_left = loc_score_penalty_right LOOP
                    IF random() < 0.5 THEN
                        loc_score_penalty_left := loc_score_penalty_left + 1;
                    END IF;
                    IF random() < 0.5 THEN
                        loc_score_penalty_right := loc_score_penalty_right + 1;
                    END IF;
                    penalty_number := penalty_number + 1;
                END LOOP;
                loc_minute_period_extra_time := loc_minute_period_extra_time + (2 * penalty_number);
            END IF;
        END LOOP; -- End loop on the first half, second half and extra time for cup
        
        ------ Calculate the end time of the game
        loc_minute_period_end := loc_minute_period_end + loc_minute_period_extra_time;

    END IF; -- End if the game needs to be simulated

    ------ Store the players stats
    UPDATE players SET
        energy = stats.energy,
        experience = stats.experience
    FROM (
        SELECT loc_array_players_id_left[i] AS id, loc_matrix_player_stats_left[i][12] AS energy, loc_matrix_player_stats_left[i][10] AS experience
        FROM generate_series(1, 21) AS i
        UNION ALL
        SELECT loc_array_players_id_right[i], loc_matrix_player_stats_right[i][12], loc_matrix_player_stats_right[i][10]
        FROM generate_series(1, 21) AS i
    ) AS stats
    WHERE players.id = stats.id;

    ------------ Store the results
    ------ Store the score
    UPDATE games SET
        date_end = date_start + ((loc_minute_period_end * INTERVAL '1 minute')
            / (SELECT speed FROM multiverses WHERE id = rec_game.id_multiverse)), -- Divide by multiverse speed
        -- date_end = date_start + INTERVAL '5 minutes', -- For testing purposes, set the end date to 5 minutes after the start date
        ---- Score of the game
        score_left = CASE WHEN loc_score_left = -1 THEN 0 ELSE loc_score_left END,
        score_right = CASE WHEN loc_score_right = -1 THEN 0 ELSE loc_score_right END,
        is_left_forfeit = CASE WHEN loc_score_left = -1 THEN TRUE ELSE FALSE END,
        is_right_forfeit = CASE WHEN loc_score_right = -1 THEN TRUE ELSE FALSE END,
        ---- Score of the penalty shootout
        score_penalty_left = loc_score_penalty_left,
        score_penalty_right = loc_score_penalty_right,
        ---- Score (cumulative) of the game with penalty shootout / 1000
        score_cumul_with_penalty_left = loc_score_left_previous +
            + CASE WHEN loc_score_left = -1 THEN 0 ELSE loc_score_left END
            + COALESCE(loc_score_penalty_left, 0) / 1000.0,
        score_cumul_with_penalty_right = loc_score_right_previous +
            + CASE WHEN loc_score_right = -1 THEN 0 ELSE loc_score_right END
            + COALESCE(loc_score_penalty_right, 0) / 1000.0
    WHERE id = rec_game.id;

    ------ Store the score if ever a game is a return game of this one
    UPDATE games SET
        score_previous_left = CASE WHEN loc_score_right = - 1 THEN 0 ELSE loc_score_right END,
        score_previous_right = CASE WHEN loc_score_left = - 1 THEN 0 ELSE loc_score_left END
    WHERE is_return_game_id_game_first_round = rec_game.id;

END;
$function$
;
