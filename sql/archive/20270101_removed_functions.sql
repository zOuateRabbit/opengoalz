-- The functions removed by sql/migrations/20270101_remove_old_functions.sql, as
-- they were in the live database. Nothing used them. Only kept to read them or
-- to bring one back: don't run this whole file.

CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
DECLARE
BEGIN
    IF TG_OP = 'INSERT' THEN
        -- Handle user creation
        INSERT INTO public.profiles(uuid_user, username, email)
        VALUES (NEW.id, NEW.raw_user_meta_data->>'username', NEW.email);

        ---- Log user history
        INSERT INTO public.profile_events (uuid_user, description)
        VALUES (NEW.id, 'User created with username: ' || NEW.raw_user_meta_data->>'username');

        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN

        ---- Remove the user from the clubs and players table
        -- UPDATE public.clubs
        -- SET username = NULL
        -- WHERE username = SELECT username FROM public.profiles WHERE uuid_user = OLD.id;

        -- UPDATE public.players
        -- SET username = NULL
        -- WHERE username = SELECT username FROM public.profiles WHERE uuid_user = OLD.id;

        ---- Handle user deletion
        DELETE FROM public.profiles WHERE uuid_user = OLD.id;

        ---- Log user history
        INSERT INTO public.profile_events (uuid_user, description)
        VALUES (OLD.id, 'User deleted with username: ' || (SELECT username FROM public.profiles WHERE uuid_user = OLD.id));

        RETURN OLD;
    END IF;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.initialize_leagues_teams_and_players()
 RETURNS void
 LANGUAGE plpgsql
AS $function$
DECLARE
    multiverse RECORD; -- Record for the multiverses loop
    game RECORD; -- Record for the game loop
    continent public.continents; -- Continent loop
    max_level_league INT8 := 2; -- Maximum level of the leagues to create
    loc_id_league INT8; -- Temporary variable to store the id of the newly created leagues
BEGIN

    -- Loop throuh all multiverses
    FOR multiverse IN (SELECT * FROM multiverses ORDER BY id) LOOP
    
        -- Create the 6 international leagues
        FOR I IN 1..6 LOOP
            INSERT INTO leagues (id_multiverse, season_number, continent, level, number, name, id_upper_league, cash_last_season)
            VALUES (multiverse.id, multiverse.season_number, NULL, 0, I, 
                CASE
                    WHEN I=1 THEN 'Champions'
                    WHEN I=2 THEN '2nd'
                    WHEN I=3 THEN '3rd'
                    ELSE I || 'th'
                END || ' International Cup',
                NULL, 0);
        END LOOP;
        
        -- Loop through the continents to create the master league of each continent
        FOR continent IN (SELECT unnest FROM unnest(enum_range(NULL::public.continents))
            WHERE unnest != 'Antarctica') LOOP

            loc_id_league := leagues_create_league( -- Function to create new league
                inp_id_multiverse := multiverse.id, -- Id of the multiverse
                inp_season_number := multiverse.season_number, -- Season number
                inp_continent := continent, -- Continent of the league
                inp_level := 1, -- Level of the league
                inp_number := 1, -- Number of the league
                inp_id_upper_league := NULL); -- Id of the upper league

            -- Create its lower leagues until max level reached
            PERFORM leagues_create_lower_leagues( -- Function to create the lower leagues
                inp_id_upper_league := loc_id_league, -- Id of the upper league
                inp_max_level := max_level_league); -- Maximum level of the league to create

        END LOOP; -- End of the loop through continents
        
        -- Generate the games_teamcomp and the games of the season 
        PERFORM main_generate_games_and_teamcomps(
            inp_id_multiverse := multiverse.id,
            inp_season_number := multiverse.season_number,
            inp_date_start := multiverse.date_season_start);

        UPDATE leagues SET is_finished = TRUE WHERE id_multiverse = multiverse.id;
        -- Populate the league games of this season
        FOR game IN (
            SELECT * FROM games
                WHERE id_multiverse = multiverse.id
                AND season_number = multiverse.season_number
                AND week_number <= 10
        ) LOOP

            -- Populate the game with the clubs
            PERFORM main_populate_game(game);

        END LOOP; -- End of the game loop

        UPDATE leagues SET is_finished = NULL WHERE id_multiverse = multiverse.id;

        -- Generate the games_teamcomp and the games of the season 
        PERFORM main_generate_games_and_teamcomps(
            inp_id_multiverse := multiverse.id,
            inp_season_number := multiverse.season_number + 1,
            inp_date_start := multiverse.date_season_end);
        
    END LOOP; -- End of the loop through multiverses

END;
$function$
;

CREATE OR REPLACE FUNCTION public.is_player_in_teamcomp(inp_id_player bigint, inp_id_game bigint)
 RETURNS boolean
 LANGUAGE plpgsql
AS $function$
BEGIN
    -- Check if the player is present in any of the available positions
    IF EXISTS (
        SELECT 1
        FROM public.games_team_comp
        WHERE id_game = inp_id_game
          AND (idgoalkeeper = inp_id_player 
                OR idleftbackwinger = inp_id_player 
                OR idleftcentralback = inp_id_player 
                OR idcentralback = inp_id_player 
                OR idrightcentralback = inp_id_player 
                OR idrightbackwinger = inp_id_player 
                OR idleftwinger = inp_id_player 
                OR idleftmidfielder = inp_id_player 
                OR idcentralmidfielder = inp_id_player 
                OR idrightmidfielder = inp_id_player 
                OR idrightwinger = inp_id_player 
                OR idleftstriker = inp_id_player 
                OR idcentralstriker = inp_id_player 
                OR idrightstriker = inp_id_player 
                OR idsub1 = inp_id_player 
                OR idsub2 = inp_id_player 
                OR idsub3 = inp_id_player 
                OR idsub4 = inp_id_player 
                OR idsub5 = inp_id_player 
                OR idsub6 = inp_id_player)
    ) THEN
        RETURN TRUE;
    ELSE
        RETURN FALSE;
    END IF;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.multiverse_before_delete()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    RAISE NOTICE 'Starting controlled deletion for multiverse % (%)', OLD.id, OLD.name;
    
    -- Lock the multiverse table to prevent concurrent operations
    LOCK TABLE multiverses IN SHARE MODE;
    RAISE NOTICE 'Acquired exclusive lock on multiverses table';
    
    DELETE from games WHERE id_multiverse = OLD.id;
    -- DELETE from players WHERE id_multiverse = OLD.id;
    DELETE from clubs WHERE id_multiverse = OLD.id;
    
    -- The original DELETE statement will handle the multiverse row itself
    RAISE NOTICE 'Finished cleaning up data for multiverse % (%)', OLD.id, OLD.name;
    
    -- Return OLD to allow the original DELETE to proceed
    RETURN OLD;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.players_check_club_players_count_no_less_than_16()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    IF (SELECT COUNT(*) FROM players
        WHERE id_club = NEW.id_club
        AND date_bid_end IS NULL
    ) <= 16 THEN
        RAISE EXCEPTION 'A club cannot have less than 16 players, cannot put to sell or fire player';
    END IF;
    RETURN NEW;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.players_pay_expenses_missed()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
    expenses_missed_being_payed integer;
BEGIN
    -- Calculate missed expenses being paid
    expenses_missed_being_payed := NEW.expenses_missed_payed - OLD.expenses_missed_payed;

    -- Check if the club has enough cash to pay the missed expenses
    IF (SELECT cash FROM clubs WHERE id = NEW.id_club) < expenses_missed_being_payed THEN
        RAISE EXCEPTION 'Club [%] does not have enough cash to pay the [%] missed expenses of player [%]', NEW.id_club, expenses_missed_being_payed, NEW.id;
    END IF;

    -- Deduct the missed expenses from the club's cash
    UPDATE clubs
    SET cash = cash - expenses_missed_being_payed
    WHERE id = NEW.id_club;

    -- Reduce the expenses_missed
    --UPDATE players SET
    --    expenses_missed = expenses_missed - expenses_missed_being_payed
    --    expenses

    RETURN NEW;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.simulate_game_fetch_player_for_event(inp_array_player_ids bigint[], inp_array_multiplier double precision[] DEFAULT '{1,1,1,1,1,1,1,1,1,1,1,1,1,1}'::double precision[])
 RETURNS bigint
 LANGUAGE plpgsql
AS $function$
DECLARE
    loc_sum float8 := 0; -- Sum of the multipliers
    loc_cumulative_prob float8 := 0; -- Cumulative probability
    loc_random_value float8; -- Random value
    I int8; -- Index for the loop
BEGIN

    -- Calculate the sum of the weights
    FOR I IN 1..14 LOOP
        loc_sum := loc_sum + inp_array_multiplier[I];
    END LOOP;

    -- Generate random value and select player
    loc_random_value := random();
    FOR I IN 1..14 LOOP
        loc_cumulative_prob := loc_cumulative_prob + (inp_array_multiplier[I] / loc_sum);
        IF loc_random_value <= loc_cumulative_prob THEN
            RETURN I;
            EXIT;
        END IF;
    END LOOP;

    RETURN NULL;
END;
$function$
;

CREATE OR REPLACE FUNCTION public.simulate_game_minute_new(INOUT inp_rec_game record)
 RETURNS record
 LANGUAGE plpgsql
AS $function$
DECLARE
    loc_goal_opportunity float4; -- Probability of opportunity
    loc_team_left_goal_opportunity float4; -- Probability of left team opportunity
    is_goal boolean;
BEGIN

RAISE NOTICE 'inp_rec_game= %', inp_rec_game;

    loc_goal_opportunity = 0.05; -- Probability of a goal opportunity
    loc_goal_opportunity = 1.0; -- Probability of a goal opportunity
    -- loc_goal_opportunity = 0.00; -- Probability of a goal opportunity (for having 0-0 scores)

RAISE NOTICE '### loc_team_left_goal_opportunity: % VS %', inp_rec_game.weights_left[4], inp_rec_game.weights_right[4];
    loc_team_left_goal_opportunity = LEAST(GREATEST((inp_rec_game.weights_left[4] / inp_rec_game.weights_right[4]) - 0.5, 0.2), 0.8);
RAISE NOTICE '### loc_team_left_goal_opportunity: %', loc_team_left_goal_opportunity;
    IF random() < loc_goal_opportunity THEN -- Simulate an opportunity
    
        IF random() < loc_team_left_goal_opportunity THEN -- Simulate an opportunity for the left team
            -- is_goal := simulate_game_goal_opportunity(
            --     inp_rec_game := inp_rec_game,
            --     context := context,
            --     is_left_club := TRUE
            -- );

            -- IF is_goal THEN
                inp_rec_game.score_left := inp_rec_game.score_left + 1;
RAISE NOTICE '### GOAL LEFT';
RAISE NOTICE 'DURING: Game [%] - [% - %]', inp_rec_game.id, inp_rec_game.score_left, inp_rec_game.score_right;

            -- END IF;
        ELSE -- Simulate an opportunity for the right team
            -- is_goal := simulate_game_goal_opportunity(
            --     inp_rec_game := inp_rec_game,
            --     context := context,
            --     is_left_club := FALSE
            -- );

            -- IF is_goal THEN
                inp_rec_game.score_right := inp_rec_game.score_right + 1;
RAISE NOTICE '### GOAL RIGHT';
RAISE NOTICE 'DURING: Game [%] - [% - %]', inp_rec_game.id, inp_rec_game.score_left, inp_rec_game.score_right;
            -- END IF;
        END IF;
    END IF;

END;
$function$
;

CREATE OR REPLACE FUNCTION public.simulate_game_speedy(inp_id_game bigint)
 RETURNS void
 LANGUAGE plpgsql
AS $function$
DECLARE
    rec_game RECORD; -- Record of the game
    loc_array_players_id_left int8[21]; -- Array of players id for 21 slots of players
    loc_array_players_id_right int8[21]; -- Array of players id for 21 slots of players
    loc_array_substitutes_left int4[21] := ARRAY[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21]; -- Array for storing substitutions
    loc_array_substitutes_right int4[21] := ARRAY[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21]; -- Array for storing substitutions
    loc_matrix_player_stats_left float4[21][12]; -- Matrix to hold player stats [21 players x {keeper, defense, passes, playmaking, winger, scoring, freekick, motivation, form, experience, stamina, energy}]
    loc_matrix_player_stats_right float4[21][12]; -- Matrix to hold player stats [21 players x {keeper, defense, passes, playmaking, winger, scoring, freekick, motivation, form, experience, stamina, energy}]
    loc_array_team_weights_left float4[7]; -- Array for team weights [left defense, central defense, right defense, midfield, left attack, central attack, right attack]
    loc_array_team_weights_right float4[7]; -- Array for team weights [left defense, central defense, right defense, midfield, left attack, central attack, right attack]
    array_player_stats float4[12]; -- Array for player stats {keeper, defense, passes, playmaking, winger, scoring, freekick, motivation, form, experience, stamina, energy}
    array_player_weights float4[7]; -- Array for player weights {left defense, central defense, right defense, midfield, left attack, central attack, right attack}
    energy_coef float4; -- Coefficient for energy (calculated each turn based on the energy of the players)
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
    index_player int; -- Index of the player
    loc_tmp float4; -- Temporary variable for calculations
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
    ------ Check if there is an error in the left teamcomp
--RAISE NOTICE '###### Game [%] - Checking teamcomps % - %', inp_id_game, rec_game.id_club_left, rec_game.id_club_right;
--RAISE NOTICE '###### Game [%] - Club% [%] VS Club% [%]', inp_id_game, rec_game.id_club_left, (SELECT array_agg(id) FROM players where id_club = rec_game.id_club_left), rec_game.id_club_right, (SELECT array_agg(id) FROM players where id_club = rec_game.id_club_right);
    BEGIN 
        ---- If the left teamcomp has an error, then try to correct it
        IF teamcomp_check_and_try_populate_if_error(
            inp_id_teamcomp := rec_game.id_teamcomp_club_left)
        IS NOT TRUE THEN
            loc_score_left := -1;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            loc_score_left := -1;
    END;
    
    ------ Check if there is an error in the right teamcomp
    BEGIN
        ---- If the right teamcomp has an error, then try to correct it
        IF teamcomp_check_and_try_populate_if_error(
            inp_id_teamcomp := rec_game.id_teamcomp_club_right)
        IS NOT TRUE THEN
            loc_score_right := -1;
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            loc_score_right := -1;
    END;

-- RAISE NOTICE 'Game [%] - Club% [% - %] Club%', inp_id_game, rec_game.id_club_left, loc_score_left, loc_score_right, rec_game.id_club_right;

    ------ If one of the clubs is forfeit
    IF loc_score_left = -1 OR loc_score_right = -1 THEN
        ---- If both clubs are forfeit
        IF loc_score_left = -1 AND loc_score_right = -1 THEN

            -- Send mails to the clubs
            INSERT INTO mails (id_club_to, created_at, sender_role, is_game_result, title, message)
            VALUES
                (rec_game.id_club_left, rec_game.date_start, 'Referee', TRUE,
                    'ERROR TEAMCOMP: For ' || string_parser(inp_entity_type := 'idGame', inp_id := rec_game.id) || ' of S' || rec_game.season_number || 'W' || rec_game.week_number,
                    'We were not able to give a valid teamcomp for the ' || string_parser(inp_entity_type := 'idGame', inp_id := rec_game.id) || ' of S' || rec_game.season_number || 'W' || rec_game.week_number || ' against ' || rec_game.name_club_right || ' but they didnt either, we will see what the league decides but it might end with a draw'),
                (rec_game.id_club_right, rec_game.date_start, 'Referee', TRUE,
                    'ERROR TEAMCOMP: For ' || string_parser(inp_entity_type := 'idGame', inp_id := rec_game.id) || ' of S' || rec_game.season_number || 'W' || rec_game.week_number,
                    'We were not able to give a valid teamcomp for the ' || string_parser(inp_entity_type := 'idGame', inp_id := rec_game.id) || ' of S' || rec_game.season_number || 'W' || rec_game.week_number || ' against ' || rec_game.name_club_left || ' but they didnt either, we will see what the league decides but it might end with a draw');

        ---- If the left club is forfeit
        ELSEIF loc_score_left = -1 THEN
            loc_score_right := 3; -- Set the right club as winner by 3-0

            -- Send mails to the clubs
            INSERT INTO mails (id_club_to, created_at, sender_role, is_game_result, title, message)
            VALUES
                (rec_game.id_club_left, rec_game.date_start, 'Referee', TRUE,
                    'ERROR TEAMCOMP: For ' || string_parser(inp_entity_type := 'idGame', inp_id := rec_game.id) || ' of S' || rec_game.season_number || 'W' || rec_game.week_number,
                    'We were not able to give a valid teamcomp for the ' || string_parser(inp_entity_type := 'idGame', inp_id := rec_game.id) || ' of S' || rec_game.season_number || 'W' || rec_game.week_number || ' against ' || rec_game.name_club_right || ' is not valid, we will see what the league decides but it might end with a 3-0 defeat'),
                (rec_game.id_club_right, rec_game.date_start, 'Referee', TRUE,
                    'ERROR TEAMCOMP: For ' || string_parser(inp_entity_type := 'idGame', inp_id := rec_game.id) || ' of S' || rec_game.season_number || 'W' || rec_game.week_number,
                    rec_game.name_club_left || ', our opponent for the ' || string_parser(inp_entity_type := 'idGame', inp_id := rec_game.id) || ' of S' || rec_game.season_number || 'W' || rec_game.week_number || ' was not able to give a valid teamcomp, we will see what the league decides but it might end with a 3-0 victory');

        ---- If the right club is forfeit
        ELSE
            loc_score_left := 3; -- Set the left club as winner by 3-0

            -- Send mails to the clubs
            INSERT INTO mails (id_club_to, created_at, sender_role, is_game_result, title, message)
            VALUES
                (rec_game.id_club_left, rec_game.date_start, 'Referee', TRUE,
                    string_parser(inp_entity_type := 'idGame', inp_id := rec_game.id) || ' of S' || rec_game.season_number || 'W' || rec_game.week_number || ': Opponent has no valid teamcomp',
                    rec_game.name_club_right || ', our opponent for the ' || string_parser(inp_entity_type := 'idGame', inp_id := rec_game.id) || ' of S' || rec_game.season_number || 'W' || rec_game.week_number || ' was not able to give a valid teamcomp, we will see what the league decides but it might end with a 3-0 victory'),
                (rec_game.id_club_right, rec_game.date_start, 'Referee', TRUE,
                    string_parser(inp_entity_type := 'idGame', inp_id := rec_game.id) || ' of S' || rec_game.season_number || 'W' || rec_game.week_number || ': Cannot validate teamcomp',
                    'We were not able to give a valid teamcomp for the ' || string_parser(inp_entity_type := 'idGame', inp_id := rec_game.id) || ' of S' || rec_game.season_number || 'W' || rec_game.week_number || ' against ' || rec_game.name_club_left || ' is not valid, we will see what the league decides but it might end with a 3-0 defeat');

        END IF;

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
            is_playing = TRUE,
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

                ------ Update players energy
                FOR I IN 1..21 LOOP
                    ---- Increase energy
                    loc_matrix_player_stats_left[I][12] := loc_matrix_player_stats_left[I][12] + 10.0 * (1.0 + loc_matrix_player_stats_left[I][11]/100.0);
                    loc_matrix_player_stats_right[I][12] := loc_matrix_player_stats_right[I][12] + 10.0 * (1.0 + loc_matrix_player_stats_right[I][11]/100.0);
                END LOOP;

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

                ------ Update players energy
                FOR I IN 1..21 LOOP
                    ---- Increase energy
                    loc_matrix_player_stats_left[I][12] := loc_matrix_player_stats_left[I][12] + 5.0 * (1.0 + loc_matrix_player_stats_left[I][11]/100.0);
                    loc_matrix_player_stats_right[I][12] := loc_matrix_player_stats_right[I][12] + 5.0 * (1.0 + loc_matrix_player_stats_right[I][11]/100.0);
                END LOOP;

            ELSE
                loc_date_start_period := loc_date_start_period + (15 + loc_minute_period_extra_time) * INTERVAL '1 minute'; -- Start date of the second prolongation is the start date of the first prolongation plus 15 minutes + extra time
                loc_minute_period_start := 105; -- Start minute of the first period
                loc_minute_period_end := loc_minute_period_start + minutes_extra_time; -- Start minute of the first period
                loc_minute_period_extra_time := 2 + ROUND(random() * 4); -- Extra time for the period

                ------ Update players energy
                FOR I IN 1..21 LOOP
                    ---- Increase energy
                    loc_matrix_player_stats_left[I][12] := loc_matrix_player_stats_left[I][12] + 5.0 * (1.0 + loc_matrix_player_stats_left[I][11]/100.0);
                    loc_matrix_player_stats_right[I][12] := loc_matrix_player_stats_right[I][12] + 5.0 * (1.0 + loc_matrix_player_stats_right[I][11]/100.0);
                END LOOP;
            END IF;

            ------ Cheat CODE to calculate only once
            ------ Calculate team weights (Array of 7 floats: LeftDefense, CentralDefense, RightDefense, MidField, LeftAttack, CentralAttack, RightAttack)
            --loc_array_team_weights_left := simulate_game_calculate_game_weights(loc_matrix_player_stats_left, loc_array_substitutes_left);
            --loc_array_team_weights_right := simulate_game_calculate_game_weights(loc_matrix_player_stats_right, loc_array_substitutes_right);

            ------ Iterate through the minutes of the game to generate the events of the game
            FOR loc_minute_game IN loc_minute_period_start..loc_minute_period_end + loc_minute_period_extra_time LOOP
     
                ------------------------------------------------------------------------
                ------------------------------------------------------------------------
                ------ Handle orders
                -- Handle orders for left club
                -- loc_array_substitutes_left := simulate_game_handle_orders(
                --     inp_teamcomp_id := rec_game.id_teamcomp_club_left,
                --     array_players_id := loc_array_players_id_left,
                --     array_substitutes := loc_array_substitutes_left,
                --     game_minute := loc_minute_game,
                --     game_period := loc_period_game,
                --     period_start := loc_date_start_period,
                --     score := loc_score_left - loc_score_right,
                --     game := rec_game);

                -- -- Handle orders for right club
                -- loc_array_substitutes_right := simulate_game_handle_orders(
                --     inp_teamcomp_id := rec_game.id_teamcomp_club_right,
                --     array_players_id := loc_array_players_id_right,
                --     array_substitutes := loc_array_substitutes_right,
                --     game_minute := loc_minute_game,
                --     game_period := loc_period_game,
                --     period_start := loc_date_start_period,
                --     score := loc_score_right - loc_score_left,
                --     game := rec_game);

                ------ Calculate the weights (Array of 7 floats: LeftDefense, CentralDefense, RightDefense, MidField, LeftAttack, CentralAttack, RightAttack)
                ---- Initialize the team weights
                loc_array_team_weights_left := '{100,100,100,100,100,100,100}';
                loc_array_team_weights_right := '{100,100,100,100,100,100,100}';
                ---- Loop through the 14 available positions of a game
                FOR I IN 1..14 LOOP

                    ---- Get the index of the player playing at the position I
                    index_player := loc_array_substitutes_left[I];

                    ---- If there is a player playing at the position I
                    IF loc_array_players_id_left[index_player] IS NOT NULL THEN
                        
                        -- Fetch the stats of the player {keeper, defense, passes, playmaking, winger, scoring, freekick, motivation, form, experience, stamina, energy}
                        FOR J IN 1..12 LOOP
                            array_player_stats[J] := loc_matrix_player_stats_left[index_player][J];
                        END LOOP;
                        -- Sum only the first 10 stats (not stamina and energy)
                        loc_tmp := (SELECT SUM(val) FROM unnest(array_player_stats[1:10]) AS val) / 10.0; -- Average stats for the player

                        -- Fetch the weights of the player playing at the position I {LeftDefense, CentralDefense, RightDefense, MidField, LeftAttack, CentralAttack, RightAttack}
                        -- array_player_weights := players_calculate_player_weight(array_player_stats, I);

                        -- Calculate the energy coefficient of the player
                        energy_coef := array_player_stats[12] / 100.0;

                        -- Add the player weights to the team weights
                        FOR J IN 1..7 LOOP
                            -- array_player_weights[J] := array_player_weights[J] * energy_coef;
                            -- loc_array_team_weights_left[J] := loc_array_team_weights_left[J] + array_player_weights[J];
                            array_player_weights[J] := loc_tmp * energy_coef;
                            loc_array_team_weights_left[J] := loc_array_team_weights_left[J] + array_player_weights[J];
                        END LOOP;

                        --Store the player weights in the game_player_stats_all table
                        INSERT INTO game_player_stats_all (id_game, id_player, position, period, minute, is_left_club_player, weights, sum_weights)
                        VALUES (
                            rec_game.id, 
                            loc_array_players_id_left[index_player], 
                            I, loc_period_game, loc_minute_game, TRUE, -- Position, period, minute of the game and if the player is from the left club
                            array_player_weights,
                            (SELECT SUM(val) FROM unnest(array_player_weights) AS val)
                        );

                        ---- Increase stats based on the player's position
                        ---- Reduce energy
                        loc_matrix_player_stats_left[index_player][12] := GREATEST(0,
                            loc_matrix_player_stats_left[index_player][12] - 1 + loc_matrix_player_stats_left[index_player][11] / 200.0);
                        ---- Increase experience
                        -- loc_matrix_player_stats_left[index_player][10] := LEAST(100,
                        --     loc_matrix_player_stats_left[index_player][10] + 0.015);

                    END IF;

                    ---- Get the index of the player playing at the position I
                    index_player := loc_array_substitutes_right[I];

                    ---- If there is a player playing at the position I
                    IF loc_array_players_id_right[index_player] IS NOT NULL THEN
                        
                        -- Fetch the stats of the player {keeper, defense, passes, playmaking, winger, scoring, freekick, motivation, form, experience, stamina, energy}
                        FOR J IN 1..12 LOOP
                            array_player_stats[J] := loc_matrix_player_stats_right[index_player][J];
                        END LOOP;
                        -- Sum only the first 10 stats (not stamina and energy)
                        loc_tmp := (SELECT SUM(val) FROM unnest(array_player_stats[1:10]) AS val) / 10.0; -- Average stats for the player

                        -- Fetch the weights of the player playing at the position I {LeftDefense, CentralDefense, RightDefense, MidField, LeftAttack, CentralAttack, RightAttack}
                        -- array_player_weights := players_calculate_player_weight(array_player_stats, I);

                        -- Calculate the energy coefficient of the player
                        energy_coef := array_player_stats[12] / 100.0;

                        -- Add the player weights to the team weights
                        FOR J IN 1..7 LOOP
                            -- array_player_weights[J] := array_player_weights[J] * energy_coef;
                            -- loc_array_team_weights_right[J] := loc_array_team_weights_right[J] + array_player_weights[J];
                            array_player_weights[J] := loc_tmp * energy_coef;
                            loc_array_team_weights_right[J] := loc_array_team_weights_right[J] + loc_tmp;
                        END LOOP;

                        --Store the player weights in the game_player_stats_all table
                        INSERT INTO game_player_stats_all (id_game, id_player, position, period, minute, is_left_club_player, weights, sum_weights)
                        VALUES (
                            rec_game.id, 
                            loc_array_players_id_right[index_player], 
                            I, loc_period_game, loc_minute_game, FALSE, -- Position, period, minute of the game and if the player is from the left club
                            array_player_weights,
                            (SELECT SUM(val) FROM unnest(array_player_weights) AS val)
                        );

                        ---- Increase stats based on the player's position
                        ---- Reduce energy
                        loc_matrix_player_stats_right[index_player][12] := GREATEST(0,
                            loc_matrix_player_stats_right[index_player][12] - 1 + loc_matrix_player_stats_right[index_player][11] / 200.0);
                        ---- Increase experience
                        -- loc_matrix_player_stats_right[index_player][10] := LEAST(100,
                        --     loc_matrix_player_stats_right[index_player][10] + 0.015);

                    END IF;

                END LOOP;

                ------ Insert a new row in the game_stats table
                INSERT INTO game_stats (id_game, period, minute, weights_left, weights_right)
                VALUES (rec_game.id, loc_period_game, loc_minute_game, loc_array_team_weights_left, loc_array_team_weights_right);

                ------ Calculate team weights (Array of 7 floats: LeftDefense, CentralDefense, RightDefense, MidField, LeftAttack, CentralAttack, RightAttack)
                -- loc_array_team_weights_left := simulate_game_calculate_game_weights(loc_matrix_player_stats_left, loc_array_substitutes_left);
                -- loc_array_team_weights_right := simulate_game_calculate_game_weights(loc_matrix_player_stats_right, loc_array_substitutes_right);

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
    FOR I IN 1..21 LOOP
        IF loc_array_players_id_left[I] IS NOT NULL THEN
            UPDATE players SET
                -- training_points_available = training_points_available + 5,
                energy = loc_matrix_player_stats_left[I][12],
                experience = loc_matrix_player_stats_left[I][10]
            WHERE id = loc_array_players_id_left[I];
        END IF;
        IF loc_array_players_id_right[I] IS NOT NULL THEN
            UPDATE players SET
                -- training_points_available = training_points_available + 5,
                energy = loc_matrix_player_stats_right[I][12],
                experience = loc_matrix_player_stats_right[I][10]
            WHERE id = loc_array_players_id_right[I];
        END IF;
    END LOOP;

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

CREATE OR REPLACE FUNCTION public.simulate_week_games(multiverse record, inp_season_number bigint, inp_week_number bigint)
 RETURNS boolean
 LANGUAGE plpgsql
AS $function$
DECLARE
    league RECORD; -- Record for the leagues loop
    club RECORD; -- Record for the clubs loop
    game RECORD; -- Record for the game loop
    is_league_game_finished bool; -- If a game from the league was played, recalculate the rankings
    pos integer; -- Position in the league
BEGIN

    ------------ Loop through all leagues of the multiverse
    FOR league IN (
        SELECT * FROM leagues WHERE id_multiverse = multiverse.id)
    LOOP

        ------ Loop through the games that need to be played for the current week of the current league
        FOR game IN
            (SELECT id FROM games
                WHERE id_league = league.id
                AND date_end IS NULL
                AND season_number <= inp_season_number
                AND week_number <= inp_week_number
                AND now() > date_start
                ORDER BY season_number, week_number, id)
        LOOP

            -- Simulate the game
            PERFORM simulate_game_main(inp_id_game := game.id);
        
        END LOOP; -- End of the loop of the games simulation

        -- Set to FALSE by default
        is_league_game_finished := FALSE;

        ------ Loop through the games that are finished for the current week of the current league
        FOR game IN
            (SELECT id FROM games
                WHERE id_league = league.id
                AND now() >= date_end
                AND is_playing = TRUE
                AND season_number <= inp_season_number
                AND week_number <= inp_week_number
                ORDER BY id)
        LOOP
            PERFORM simulate_game_set_is_played(inp_id_game := game.id);

            -- Say that a game from the league was finished
            is_league_game_finished := TRUE;
        
        END LOOP; -- End of the loop of the games simulation

        -- If a game from the league was played, recalculate the rankings
        IF is_league_game_finished = TRUE THEN
            -- Calculate rankings for normal leagues
            IF league.LEVEL > 0 AND multiverse.week_number <= 10 THEN
                -- Calculate rankings for each clubs in the league
                pos := 1;
                FOR club IN
                    (SELECT * FROM clubs
                        WHERE id_league = league.id
                        ORDER BY league_points DESC,
                            (league_goals_for - league_goals_against) DESC,
                            pos_last_season,
                            created_at ASC)
                LOOP
                    -- Update the position in the league of this club
                    UPDATE clubs
                        SET pos_league = pos
                        WHERE id = club.id;

                    -- Update the leagues rankings
                    UPDATE leagues
                        SET id_clubs[pos] = club.id,
                        points[pos] = club.league_points
                        WHERE id = league.id;

                    -- Update the position
                    pos := pos + 1;
                    
                END LOOP; -- End of the loop through clubs
            END IF; -- End of the calculation of the rankings of the normal leagues
        END IF; -- End of the check if a game from the league was played
    END LOOP; -- End of the loop through leagues

    ------ If all games of the week are finished, return TRUE
    IF (
        -- Check if there are games from the current week that are not finished
        SELECT COUNT(id)
        FROM games
        WHERE is_playing <> FALSE
        AND season_number = inp_season_number
        AND week_number = inp_week_number) > 0
    THEN
        RETURN FALSE;
    ELSE
        RETURN TRUE;
    END IF;
    
END;
$function$
;

CREATE OR REPLACE FUNCTION public.teamcomp_fetch_players(inp_id_teamcomp bigint)
 RETURNS TABLE(position_id integer, position_name text, players_coef double precision[], id_players bigint, full_name text, subs integer, players_stats double precision[], players_stats_other double precision[])
 LANGUAGE plpgsql
AS $function$
BEGIN
    RETURN QUERY
    WITH teamcomp AS (
        SELECT
            UNNEST(ARRAY[
                gt.idgoalkeeper,
                gt.idleftbackwinger,
                gt.idleftcentralback,
                gt.idcentralback,
                gt.idrightcentralback,
                gt.idrightbackwinger,
                gt.idleftwinger,
                gt.idleftmidfielder,
                gt.idcentralmidfielder,
                gt.idrightmidfielder,
                gt.idrightwinger,
                gt.idleftstriker,
                gt.idcentralstriker,
                gt.idrightstriker,
                gt.idsub1,
                gt.idsub2,
                gt.idsub3,
                gt.idsub4,
                gt.idsub5,
                gt.idsub6
            ]) AS id_players,
            UNNEST(ARRAY[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]) AS position_id -- Match positions
        FROM games_teamcomp gt
        WHERE gt.id = inp_id_teamcomp
    )
    SELECT
        teamcomp.position_id,
        games_possible_position.position_name,
        games_possible_position.coefs::double precision[] AS players_coef,
        teamcomp.id_players,
        (players.first_name || ' ' || players.last_name) AS full_name,
        teamcomp.position_id AS subs,
        ARRAY[
            COALESCE(players.keeper, 0),
            COALESCE(players.defense, 0),
            COALESCE(players.passes, 0),
            COALESCE(players.playmaking, 0),
            COALESCE(players.winger, 0),
            COALESCE(players.scoring, 0),
            COALESCE(players.freekick, 0)
        ] AS players_stats,
        ARRAY[
            COALESCE(players.motivation, 0),
            COALESCE(players.form, 0),
            COALESCE(players.experience, 0),
            COALESCE(players.energy, 0),
            COALESCE(players.stamina, 0)
        ] AS players_stats_other
    FROM
        teamcomp
    JOIN
        games_possible_position ON teamcomp.position_id = games_possible_position.id
    LEFT JOIN
        players ON teamcomp.id_players = players.id
    ORDER BY
        teamcomp.position_id;
END;
$function$
;

