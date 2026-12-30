-- Username of the user who is calling, NULL if there is none.
--
-- Used by the row level security policies, so users must be able to call it.
CREATE OR REPLACE FUNCTION public.my_username()
 RETURNS text
 LANGUAGE sql
 STABLE
 SECURITY DEFINER
 SET search_path = ''
AS $function$
    SELECT username FROM public.profiles WHERE uuid_user = auth.uid();
$function$;
