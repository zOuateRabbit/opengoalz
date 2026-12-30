-- Two notes on an embodied player.
--
-- notes, notes_small: the notes of the club, only changed by its manager.
-- user_notes: the note of the user who embodies the player, only changed by them.
-- Everyone who is logged in can still read them.
--
-- Run it with psql from this folder. Safe to run several times. If the
-- security piece 3 is run again, run this one after it.

BEGIN;

ALTER TABLE public.players ADD COLUMN IF NOT EXISTS user_notes text NOT NULL DEFAULT ''
    CONSTRAINT players_user_notes_check CHECK (length(user_notes) <= 10000);
COMMENT ON COLUMN public.players.user_notes IS 'Note of the user who embodies the player';

GRANT UPDATE (user_notes) ON public.players TO authenticated;

\ir ../triggers/players_check_user_update.sql
\ir ../triggers/players_clear_user_notes.sql

REVOKE EXECUTE ON FUNCTION public.trigger_players_clear_user_notes FROM PUBLIC, anon, authenticated;

NOTIFY pgrst, 'reload schema';

COMMIT;
