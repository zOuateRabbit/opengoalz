-- Training of an embodied player: only the manager of the club can change it,
-- not the user who embodies the player any more.
--
-- Run it with psql from this folder. Safe to run several times.

BEGIN;

\ir ../triggers/players_check_user_update.sql

COMMIT;
