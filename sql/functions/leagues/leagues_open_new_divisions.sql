-- When users manage all the clubs of the lowest division of a continent, opens the
-- division below: 2 leagues under each league, with their clubs, players and games.
--
-- Called by the game loop, every minute. The time of the multiverse doesn't change:
-- the games that should already have been played are simulated right after, by
-- main_simulate_week_games.
--
-- After week 10 the promotion games have started: the new division only plays its
-- championship, and joins the promotions the next season.
CREATE OR REPLACE FUNCTION public.leagues_open_new_divisions(inp_multiverse record)
RETURNS void
LANGUAGE plpgsql
AS $function$
DECLARE
    is_late CONSTANT BOOLEAN := inp_multiverse.week_number > 10;
    rec_continent RECORD;
    rec_league RECORD;
    rec_game RECORD;
    id_leagues_above BIGINT[]; -- Lowest leagues until now
    id_leagues_new BIGINT[];
BEGIN

    ------ Continents where the lowest division has no free club
    FOR rec_continent IN (
        SELECT leagues.continent, leagues.level
        FROM leagues
        JOIN clubs ON clubs.id_league = leagues.id
        WHERE leagues.id_multiverse = inp_multiverse.id
        AND leagues.level = (SELECT MAX(level) FROM leagues AS lowest
            WHERE lowest.id_multiverse = inp_multiverse.id AND lowest.continent = leagues.continent)
        GROUP BY leagues.continent, leagues.level
        HAVING COUNT(clubs.username) = COUNT(*)
    ) LOOP

        ---- Leagues, clubs and players
        SELECT ARRAY_AGG(id ORDER BY number) INTO id_leagues_above FROM leagues
        WHERE id_multiverse = inp_multiverse.id AND continent = rec_continent.continent AND level = rec_continent.level;

        FOR rec_league IN (SELECT id, level FROM leagues WHERE id = ANY(id_leagues_above) ORDER BY number) LOOP
            PERFORM leagues_create_lower_leagues(
                inp_id_upper_league := rec_league.id,
                inp_max_level := rec_league.level + 1);
        END LOOP;

        SELECT ARRAY_AGG(id) INTO id_leagues_new FROM leagues WHERE id_upper_league = ANY(id_leagues_above);

        ---- The leagues above were the lowest: instead of the friendly games of weeks 13 and 14
        ---- between their 4th, 5th and 6th, they now play the promotion games
        DELETE FROM games
        WHERE id_multiverse = inp_multiverse.id
        AND id_league_club_left = ANY(id_leagues_above)
        AND id_games_description BETWEEN 431 AND 443
        AND date_end IS NULL
        AND season_number > inp_multiverse.season_number - CASE WHEN is_late THEN 0 ELSE 1 END;

        ---- Games of this season, and of the next one (always created in advance)
        PERFORM main_generate_games_and_teamcomps(
            inp_id_multiverse := inp_multiverse.id,
            inp_season_number := inp_multiverse.season_number,
            inp_date_start := inp_multiverse.date_season_start,
            inp_id_leagues := id_leagues_new,
            inp_is_league_only := is_late);
        PERFORM main_generate_games_and_teamcomps(
            inp_id_multiverse := inp_multiverse.id,
            inp_season_number := inp_multiverse.season_number + 1,
            inp_date_start := inp_multiverse.date_season_end,
            inp_id_leagues := id_leagues_new);

        ---- Clubs of the championship games of this season
        FOR rec_game IN (
            SELECT * FROM games
            WHERE id_league = ANY(id_leagues_new)
            AND season_number = inp_multiverse.season_number
            AND week_number <= 10
            ORDER BY id
        ) LOOP
            PERFORM main_populate_game(rec_game);
        END LOOP;

        ---- Same state as the other leagues and clubs
        UPDATE leagues SET is_finished = CASE WHEN is_late THEN TRUE ELSE NULL END
        WHERE id = ANY(id_leagues_new);
        UPDATE clubs SET season_number = inp_multiverse.season_number
        WHERE id_league = ANY(id_leagues_new);

    END LOOP;

END;
$function$;

ALTER FUNCTION public.leagues_open_new_divisions(record) OWNER TO postgres;
REVOKE EXECUTE ON FUNCTION public.leagues_open_new_divisions(record) FROM PUBLIC, anon, authenticated;
