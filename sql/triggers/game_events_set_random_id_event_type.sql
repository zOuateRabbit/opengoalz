CREATE OR REPLACE FUNCTION public.trigger_game_events_set_random_id_event_type()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
DECLARE
  loc_id_event_type bigint;
BEGIN
  SELECT id INTO loc_id_event_type
  FROM game_events_type
  WHERE event_type = NEW.event_type
  ORDER BY RANDOM()
  LIMIT 1;

  NEW.id_event_type = loc_id_event_type;
  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS before_insert_game_events ON public.game_events;
CREATE TRIGGER before_insert_game_events
BEFORE INSERT ON public.game_events
FOR EACH ROW
EXECUTE FUNCTION public.trigger_game_events_set_random_id_event_type();
