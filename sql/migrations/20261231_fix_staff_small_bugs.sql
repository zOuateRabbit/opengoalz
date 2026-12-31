-- Smaller bugs of the engine (docs/ENGINE_BUGS.md, number 6).
--
-- - Coach and scout: a mail when one dies, 1000 only paid for a new one, the
--   former one leaves the staff
-- - Scouting: the scout counts fully and the coach half (it was the coach only)
-- - Right back and right centre back: mirror of the left ones
-- - Typos in the mails, history of the clubs, debug lines
--
-- Run it with psql from this folder (\ir reads the files of the functions).
-- Safe to run several times.

BEGIN;

\ir ../functions/clubs/trigger_club_staff_update.sql
\ir ../functions/players/trigger_player_handle_death.sql
\ir ../functions/players/players_calculate_player_weight.sql
\ir ../functions/main/main_handle_clubs_loops.sql
\ir ../functions/simulate_game/simulate_game_set_is_played.sql
\ir ../functions/transfers/transfers_handle_new_bid.sql

-- Players who still count as staff after having been replaced
UPDATE public.players SET is_staff = FALSE
WHERE is_staff AND NOT EXISTS (SELECT 1 FROM public.clubs WHERE players.id IN (clubs.id_coach, clubs.id_scout));

COMMIT;
