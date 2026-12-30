-- Security, piece 4b: a line-up (and its orders) is only seen by the manager of
-- the club until the game starts, then by everyone.
--
-- NOT BEFORE the app that accepts a hidden line-up is online: version 0.0.9
-- shows an error instead of the page of a game that is not played yet.
--
-- Safe to run several times.

BEGIN;

DROP POLICY IF EXISTS "Enable read for all users" ON public.games_teamcomp;
DROP POLICY IF EXISTS "Read the played line-ups and those of the user" ON public.games_teamcomp;
CREATE POLICY "Read the played line-ups and those of the user" ON public.games_teamcomp
    FOR SELECT TO authenticated
    USING (is_played OR id_club IN (SELECT id FROM public.clubs WHERE username = (SELECT public.my_username())));

COMMIT;
