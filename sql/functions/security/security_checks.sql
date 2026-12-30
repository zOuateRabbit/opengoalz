-- Checks used by the functions that the app can call.
--
-- These functions run with the rights of their owner (SECURITY DEFINER), so
-- row level security does not protect them: each one must check by itself that
-- the club or the player belongs to the user who is calling.
--
-- The checks only apply to a direct call from a logged-in user. The game loop
-- (pg_cron), and triggers calling these functions, are not restricted.

------ Is it a direct call from a logged-in user ?
CREATE OR REPLACE FUNCTION public.is_user_call()
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path = ''
AS $function$
    SELECT COALESCE(auth.role(), '') = 'authenticated' AND pg_trigger_depth() = 0;
$function$;

------ Raise an error if the club does not belong to the user
CREATE OR REPLACE FUNCTION public.check_user_owns_club(inp_id_club bigint)
 RETURNS void
 LANGUAGE plpgsql
 STABLE
 SET search_path = ''
AS $function$
BEGIN
    IF public.is_user_call() AND NOT EXISTS (
        SELECT 1
        FROM public.clubs
        JOIN public.profiles ON profiles.username = clubs.username
        WHERE clubs.id = inp_id_club
        AND profiles.uuid_user = auth.uid()
    ) THEN
        RAISE EXCEPTION 'You do not manage this club' USING ERRCODE = 'insufficient_privilege';
    END IF;
END;
$function$;

------ Raise an error if the username is not the one of the user
CREATE OR REPLACE FUNCTION public.check_user_is(inp_username text)
 RETURNS void
 LANGUAGE plpgsql
 STABLE
 SET search_path = ''
AS $function$
BEGIN
    IF public.is_user_call() AND NOT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE profiles.username = inp_username
        AND profiles.uuid_user = auth.uid()
    ) THEN
        RAISE EXCEPTION 'You cannot act for another user' USING ERRCODE = 'insufficient_privilege';
    END IF;
END;
$function$;
