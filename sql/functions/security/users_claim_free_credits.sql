-- Free credits: 500, once every 7 days. Returns the credits now available.
CREATE OR REPLACE FUNCTION public.users_claim_free_credits()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = public, extensions, pg_temp
AS $function$
DECLARE
    loc_credits integer;
    loc_date_next timestamptz;
BEGIN
    -- One single update: two claims at the same time cannot both succeed
    UPDATE profiles SET
        credits_available = credits_available + 500,
        date_last_credits_claim = NOW()
    WHERE uuid_user = auth.uid()
    AND (date_last_credits_claim IS NULL OR date_last_credits_claim <= NOW() - INTERVAL '7 days')
    RETURNING credits_available INTO loc_credits;

    IF NOT FOUND THEN
        SELECT date_last_credits_claim + INTERVAL '7 days' INTO loc_date_next FROM profiles WHERE uuid_user = auth.uid();
        IF loc_date_next IS NULL THEN
            RAISE EXCEPTION 'User not found';
        END IF;
        RAISE EXCEPTION 'You already claimed your free credits, the next ones are available on % UTC',
            to_char(loc_date_next AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI');
    END IF;

    RETURN loc_credits;
END;
$function$;
