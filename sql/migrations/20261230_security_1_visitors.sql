-- Security, piece 1: visitors without an account (role "anon").
--
-- Before: anon could update clubs and players, write bids, orders and mails,
-- and call every function of the game.
-- After: anon can only read what the login and register pages need.
--
-- The game loop is not affected: pg_cron runs as postgres, the owner.
-- Safe to run several times.

BEGIN;

------ Tables and sequences: remove everything
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM anon;

------ The register page checks that the username and email are not taken, and
------ the login page still finds the email from the username.
------ TODO (piece 5): remove email, once the login is by email only.
GRANT SELECT (username, email) ON public.profiles TO anon;

------ Functions: PostgreSQL lets everyone (PUBLIC) call a new function, so
------ revoking from anon alone would change nothing.
------ Logged-in users and the server keep their access (piece 2 reduces it).
GRANT EXECUTE ON ALL ROUTINES IN SCHEMA public TO authenticated, service_role;
REVOKE EXECUTE ON ALL ROUTINES IN SCHEMA public FROM PUBLIC, anon;

------ Same rules for what will be created later by postgres
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON TABLES FROM anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON SEQUENCES FROM anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON ROUTINES FROM anon;
-- The PUBLIC default can only be removed for all schemas at once
ALTER DEFAULT PRIVILEGES FOR ROLE postgres REVOKE EXECUTE ON ROUTINES FROM PUBLIC;

------ Tell the API to reload the permissions
NOTIFY pgrst, 'reload schema';

COMMIT;
