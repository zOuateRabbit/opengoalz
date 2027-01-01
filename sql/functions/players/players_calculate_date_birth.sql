CREATE OR REPLACE FUNCTION public.players_calculate_date_birth(inp_id_multiverse bigint, inp_age double precision DEFAULT NULL::double precision)
 RETURNS timestamp with time zone
 LANGUAGE plpgsql
AS $function$
DECLARE
  multiverse_speed double precision;
BEGIN
  -- Get the speed from the multiverses table
  SELECT speed INTO multiverse_speed FROM multiverses WHERE id = inp_id_multiverse;

  -- If inp_age is NULL, generate a random age
  IF inp_age IS NULL THEN
    inp_age := 15 + (random() * (32 - 15));
  END IF;

  -- Calculate and return the date of birth
  RETURN NOW() - (inp_age * 14 * 7 * 24 * 60 * 60 / multiverse_speed) * INTERVAL '1 second';
END;
$function$;
