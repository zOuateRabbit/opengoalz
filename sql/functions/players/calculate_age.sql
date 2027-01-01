CREATE OR REPLACE FUNCTION public.calculate_age(inp_multiverse_speed bigint, inp_date_birth timestamp with time zone, inp_date_now timestamp with time zone DEFAULT now())
 RETURNS double precision
 LANGUAGE plpgsql
AS $function$
BEGIN
  -- 60 seconds/minute * 60 minutes/hour * 24 hours/day * 7 days/week * 14 weeks/season = 8 467 200 seconds/season
  -- RETURN EXTRACT(EPOCH FROM (inp_date_now - inp_date_birth)) / (8467200 / inp_multiverse_speed::double precision);
  RETURN EXTRACT(EPOCH FROM (inp_date_now - inp_date_birth)) * inp_multiverse_speed / 8467200;
END;
$function$
;
