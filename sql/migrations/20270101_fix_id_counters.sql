-- Some rows have a higher id than the counter that gives the next one: 10 mails
-- of May 2025, the second multiverse, and lists filled in by hand. Once the
-- counter reaches one of them, the insert fails ("duplicate key"): for a mail,
-- it stops the whole multiverse.
--
-- Moves these counters after the highest id. Never moves one back.
-- A counter is not put back by a ROLLBACK: this can't be tried without doing it.
--
-- Run it with psql AS postgres. Safe to run several times.

DO $$
DECLARE
    name_table TEXT;
    name_counter TEXT;
    highest BIGINT;
    counter BIGINT;
BEGIN
    FOREACH name_table IN ARRAY ARRAY[
        'mails', 'multiverses', 'games_description', 'games_possible_position', 'game_events_type'
    ] LOOP
        name_counter := pg_get_serial_sequence('public.' || name_table, 'id');
        EXECUTE format('SELECT MAX(id) FROM public.%I', name_table) INTO highest;
        EXECUTE format('SELECT last_value FROM %s', name_counter) INTO counter;
        IF highest > counter THEN
            PERFORM setval(name_counter, highest);
            RAISE NOTICE '%: counter moved from % to %', name_table, counter, highest;
        END IF;
    END LOOP;
END $$;
