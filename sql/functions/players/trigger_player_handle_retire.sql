CREATE OR REPLACE FUNCTION trigger_players_handle_retire()
RETURNS TRIGGER AS $$
DECLARE
    descriptions TEXT[] := ARRAY[
        'Retired due to age',
        'Retired due to injury',
        'Retired to pursue a coaching career',
        'Retired to spend more time with family',
        'Retired to focus on personal business',
        'Retired due to health reasons',
        'Retired to become a sports analyst',
        'Retired to travel the world',
        'Retired to write a book',
        'Retired to start a charity foundation',
        'Retired to become a mentor for young players',
        'Retired to pursue higher education',
        'Retired to explore new opportunities'
    ];
    random_description TEXT;
    player_string_parser TEXT;
BEGIN

    player_string_parser := string_parser(inp_entity_type := 'idPlayer', inp_id := NEW.id);

    -- Select a random description from the array
    random_description := descriptions[floor(random() * array_length(descriptions, 1) + 1)::int];
    ------ Insert a new row in the history table
    INSERT INTO players_history (id_player, id_club, description)
    VALUES (NEW.id, NEW.id_club, random_description);

    ------ Send mails to the club to inform them of the retirement of the player
    INSERT INTO mails (id_club_to, sender_role, is_club_info, title, message)
        SELECT 
            id AS id_club_to, 'Secretary' AS sender_role, TRUE AS is_club_info,
            player_string_parser || ' has retired' AS title,
            player_string_parser || ' has retired, let''s wish him the best in his future life ! He stays at the club and is still paid: name him coach or scout in the Staff page, or fire him' AS message
        FROM 
            clubs
        WHERE id = NEW.id_club;

    ------ Send mails to clubs following or poaching the player
    INSERT INTO mails (id_club_to, sender_role, is_transfer_info, title, message)
        SELECT DISTINCT id_club, 'Scouts', TRUE,
            player_string_parser || ' has retired',
            player_string_parser || ' has retired, he is no longer available for transfer.'
        FROM (
            SELECT id_club FROM players_favorite WHERE id_player = NEW.id
            UNION
            SELECT id_club FROM players_poaching WHERE id_player = NEW.id
        ) AS clubs;

    ------ Remove the retired player from all team compositions
    PERFORM player_remove_from_teamcomps(NEW);

    ------ The squad has one player less
    UPDATE clubs SET
        number_players = (SELECT COUNT(*) FROM players WHERE id_club = NEW.id_club AND date_retire IS NULL)
    WHERE id = NEW.id_club;

    ------ Reset the player
    UPDATE players SET
        expenses_missed = 0,
        --expenses_target = 0, -- Dont remember why ?
        training_points_available = 0, training_points_used = 0
    WHERE id = NEW.id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
