-- Security, piece 5b: the emails of the users are private.
--
-- They were copied in profiles, where everyone could read them. They only stay
-- in auth.users.
--
-- NOT BEFORE the app with the login by email only is online: version 0.0.9
-- reads profiles.email when someone registers or logs in with a username.
--
-- Run it with psql from this folder, as supabase_admin (the trigger is on a
-- table of the auth schema). Safe to run several times.

BEGIN;

\ir ../users/users_handle_user_created.sql

ALTER TABLE public.profiles DROP COLUMN IF EXISTS email;

NOTIFY pgrst, 'reload schema';

COMMIT;
