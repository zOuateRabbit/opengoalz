-- Security, piece 5: mails, chat, profiles, credits, and the other game tables.
--
-- Before: any logged-in user could read all the mails, write as someone else,
-- and give themselves credits.
-- After:
--   mails: read by their sender and recipients, written under one's own name
--     (20 a day); a recipient changes is_read, is_favorite and date_delete
--   chat: written under one's own name
--   profiles: a user changes their default club and their deletion date
--   credits: 500 every 7 days, with users_claim_free_credits
--   other tables of the game: read only
--
-- Also: a manager cannot cancel the departure of a player who asked to leave.
--
-- The emails: see 20261230_security_5b_private_emails.sql
--
-- Run it with psql from this folder (\ir reads the files of the functions).
-- Safe to run several times.

BEGIN;

ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS date_last_credits_claim timestamptz;

\ir ../functions/security/users_claim_free_credits.sql
\ir ../triggers/mails_check_user_insert.sql
\ir ../triggers/profiles_check_user_update.sql
\ir ../triggers/players_check_user_update.sql

REVOKE EXECUTE ON FUNCTION
    public.users_claim_free_credits,
    public.trigger_mails_check_user_insert,
    public.trigger_profiles_check_user_update
FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.users_claim_free_credits TO authenticated;

------ The account of a user who sent or received mails can be deleted
ALTER TABLE public.mails
    DROP CONSTRAINT IF EXISTS messages_mail_username_from_fkey,
    DROP CONSTRAINT IF EXISTS messages_mail_username_to_fkey,
    ADD CONSTRAINT messages_mail_username_from_fkey FOREIGN KEY (username_from)
        REFERENCES public.profiles(username) ON UPDATE CASCADE ON DELETE SET NULL,
    ADD CONSTRAINT messages_mail_username_to_fkey FOREIGN KEY (username_to)
        REFERENCES public.profiles(username) ON UPDATE CASCADE ON DELETE CASCADE;
CREATE INDEX IF NOT EXISTS mails_username_from_idx ON public.mails (username_from, created_at) WHERE username_from IS NOT NULL;

------ Lock 1: columns
REVOKE ALL ON
    public.mails, public.messages, public.profiles,
    public.clubs_history, public.clubs_history_weekly, public.countries,
    public.game_events, public.game_events_type, public.game_player_stats_all, public.game_player_stats_best,
    public.game_stats, public.games, public.games_description, public.games_possible_position,
    public.leagues, public.multiverses, public.players_history, public.players_history_stats,
    public.profile_events, public.transfers_history
FROM authenticated;
GRANT SELECT ON
    public.mails, public.messages, public.profiles,
    public.clubs_history, public.clubs_history_weekly, public.countries,
    public.game_events, public.game_events_type, public.game_player_stats_all, public.game_player_stats_best,
    public.game_stats, public.games, public.games_description, public.games_possible_position,
    public.leagues, public.multiverses, public.players_history, public.players_history_stats,
    public.profile_events, public.transfers_history
TO authenticated;
GRANT INSERT (id_club_to, username_to, username_from, title, message), UPDATE (is_read, is_favorite, date_delete)
    ON public.mails TO authenticated;
GRANT INSERT (profile_id, content) ON public.messages TO authenticated;
GRANT UPDATE (id_default_club, date_delete) ON public.profiles TO authenticated;

-- A new table is closed to users until it is granted
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON TABLES FROM authenticated;

------ Lock 2: rows
DROP POLICY IF EXISTS "Enable insert for all users" ON public.mails;
DROP POLICY IF EXISTS "Enable read for all users" ON public.mails;
DROP POLICY IF EXISTS "Enable update for all users" ON public.mails;
DROP POLICY IF EXISTS "Read the mails sent or received" ON public.mails;
DROP POLICY IF EXISTS "Write mails under one's own name" ON public.mails;
DROP POLICY IF EXISTS "Update the mails received" ON public.mails;
CREATE POLICY "Read the mails sent or received" ON public.mails
    FOR SELECT TO authenticated
    USING (username_to = (SELECT public.my_username())
        OR username_from = (SELECT public.my_username())
        OR id_club_to IN (SELECT id FROM public.clubs WHERE username = (SELECT public.my_username())));
CREATE POLICY "Write mails under one's own name" ON public.mails
    FOR INSERT TO authenticated
    WITH CHECK (username_from = (SELECT public.my_username()));
CREATE POLICY "Update the mails received" ON public.mails
    FOR UPDATE TO authenticated
    USING (username_to = (SELECT public.my_username())
        OR id_club_to IN (SELECT id FROM public.clubs WHERE username = (SELECT public.my_username())));

DROP POLICY IF EXISTS "Enable insert for authenticated users only" ON public.messages;
DROP POLICY IF EXISTS "Write in the chat under one's own name" ON public.messages;
CREATE POLICY "Write in the chat under one's own name" ON public.messages
    FOR INSERT TO authenticated
    WITH CHECK (profile_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Enable insert for authenticated users only" ON public.players_history;

NOTIFY pgrst, 'reload schema';

COMMIT;
