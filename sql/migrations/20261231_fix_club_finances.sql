-- Weekly finances of the clubs (docs/ENGINE_BUGS.md, number 7).
--
-- - A club in debt pays nothing. Before, it paid negative salaries and budgets,
--   which brought its cash back to 0. Its players are still owed their salary.
-- - The salaries of the staff count in the total expenses of the club, and so in
--   the money of its league.
--
-- Run it with psql from this folder (\ir reads the file of the function).
-- Safe to run several times.

BEGIN;

\ir ../functions/main/main_handle_clubs_loops.sql

COMMIT;
