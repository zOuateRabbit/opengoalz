-- Indexes for the searches the app and the engine make the most, which read the
-- whole table until now. Nothing changes in the game, it is only faster.
--
-- Run it with psql AS postgres. Safe to run several times.

BEGIN;

-- Give up rather than block the game if a table is busy
SET LOCAL lock_timeout = '5s';

-- Mails of a club, and of a user
CREATE INDEX IF NOT EXISTS mails_id_club_to_idx
    ON public.mails (id_club_to, created_at);
CREATE INDEX IF NOT EXISTS mails_username_to_idx
    ON public.mails (username_to, created_at) WHERE username_to IS NOT NULL;

-- Games of a league (read every minute by main_simulate_week_games), and of a club
CREATE INDEX IF NOT EXISTS games_id_league_idx
    ON public.games (id_league, season_number, week_number);
CREATE INDEX IF NOT EXISTS games_id_club_left_idx
    ON public.games (id_club_left, season_number);
CREATE INDEX IF NOT EXISTS games_id_club_right_idx
    ON public.games (id_club_right, season_number);

-- Line-ups of a club (read twice for each game simulated)
CREATE INDEX IF NOT EXISTS games_teamcomp_id_club_idx
    ON public.games_teamcomp (id_club, season_number, week_number);

-- Best stats of a player
CREATE INDEX IF NOT EXISTS game_player_stats_best_id_player_idx
    ON public.game_player_stats_best (id_player);

-- History of a club
CREATE INDEX IF NOT EXISTS clubs_history_id_club_idx
    ON public.clubs_history (id_club);
CREATE INDEX IF NOT EXISTS clubs_history_weekly_id_club_idx
    ON public.clubs_history_weekly (id_club, season_number, week_number);

COMMIT;
