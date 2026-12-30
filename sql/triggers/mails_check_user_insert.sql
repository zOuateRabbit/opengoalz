-- Checks a mail written by a user (the ones of the game are written as postgres).
--
-- The sender is checked by the policy
-- (sql/migrations/20261230_security_5_mails_profiles.sql).
CREATE OR REPLACE FUNCTION public.trigger_mails_check_user_insert()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path = public, extensions, pg_temp
AS $function$
BEGIN
    IF num_nonnulls(NEW.id_club_to, NEW.username_to) <> 1 THEN
        RAISE EXCEPTION 'A mail is sent either to a club or to a user';
    END IF;
    IF LENGTH(TRIM(NEW.title)) NOT BETWEEN 1 AND 200 THEN
        RAISE EXCEPTION 'The title must have between 1 and 200 characters';
    END IF;
    IF LENGTH(NEW.message) > 10000 THEN
        RAISE EXCEPTION 'The message cannot be longer than 10 000 characters';
    END IF;

    ------ 20 mails a day (the user is locked: mails are counted one by one)
    PERFORM 1 FROM profiles WHERE uuid_user = auth.uid() FOR UPDATE;
    IF (SELECT COUNT(*) FROM mails WHERE username_from = my_username() AND created_at > NOW() - INTERVAL '1 day') >= 20 THEN
        RAISE EXCEPTION 'You cannot send more than 20 mails a day';
    END IF;

    NEW.sender_role := NULL; -- Only for the mails of the game (Treasurer, Scouts...)

    RETURN NEW;
END;
$function$;

CREATE OR REPLACE TRIGGER mails_check_user_insert_trigger
BEFORE INSERT ON public.mails
FOR EACH ROW WHEN (current_user = 'authenticated')
EXECUTE FUNCTION public.trigger_mails_check_user_insert();
