-- The first club of a user is free, each other one costs 500 credits.
-- Before, the first one was charged too: new users ended with -500 credits.
--
-- Run it with psql from this folder. Safe to run several times.

BEGIN;

\ir ../functions/clubs/club_handle_new_user_asignement.sql

COMMIT;
