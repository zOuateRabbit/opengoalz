CREATE OR REPLACE PROCEDURE public.clean_data()
LANGUAGE plpgsql
AS $procedure$
DECLARE
    rec_multiverse RECORD; -- Multiverse that started a new season
BEGIN

    -- Delete the game_player_stats_all because it takes too much space
    DELETE FROM game_player_stats_all gpsa
    WHERE gpsa.id_game IN (
        SELECT g.id FROM games g
        WHERE g.season_number < (
            SELECT m.season_number FROM multiverses m WHERE m.id = g.id_multiverse
        )
    );

    -- Delete mails that must be deleted
    DELETE FROM mails WHERE now() > date_delete;

    -- Delete mails if more than 900 mails per club
    WITH ranked_mails AS (
        SELECT
            id,
            ROW_NUMBER() OVER (PARTITION BY id_club_to ORDER BY created_at DESC) AS rn
        FROM mails
        WHERE is_favorite = FALSE
    )
    DELETE FROM mails
    WHERE id IN (
        SELECT id
        FROM ranked_mails
        WHERE rn > 900
    );

    ------ Delete the players poaching
    DELETE FROM players_poaching
    WHERE to_delete = TRUE
    AND affinity < 0;

    ------ Delete users scheduled for deletion
    DELETE FROM auth.users
    WHERE id IN (
        SELECT uuid_user
        FROM public.profiles
        WHERE NOW() >= date_delete
    );

    ------ Delete what is more than 30 seasons old: reading the whole history is
    ------ slow, so only once after each new season
    FOR rec_multiverse IN (
        SELECT id, season_number FROM multiverses
        WHERE season_cleaned IS DISTINCT FROM season_number
        ORDER BY id
    ) LOOP

        DELETE FROM games
        WHERE id_multiverse = rec_multiverse.id
        AND season_number < rec_multiverse.season_number - 30;

        DELETE FROM clubs_history_weekly
        USING clubs
        WHERE clubs.id = clubs_history_weekly.id_club
        AND clubs.id_multiverse = rec_multiverse.id
        AND clubs_history_weekly.season_number < rec_multiverse.season_number - 30;

        DELETE FROM players_history_stats
        USING players
        WHERE players.id = players_history_stats.id_player
        AND players.id_multiverse = rec_multiverse.id
        AND players_history_stats.season_number < rec_multiverse.season_number - 30;

        UPDATE multiverses SET season_cleaned = rec_multiverse.season_number
        WHERE id = rec_multiverse.id;

    END LOOP;

    ------ Delete multiverses scheduled for deletion
    CALL clean_multiverse_to_delete();

END;
$procedure$;
