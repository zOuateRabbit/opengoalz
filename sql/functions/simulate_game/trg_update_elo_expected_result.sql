CREATE OR REPLACE FUNCTION public.trg_update_elo_expected_result()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    ------- Calculate the expected ELO result of the game
    UPDATE games
        SET expected_elo_result = expected_elo_result || 1.0 / (1.0 + POWER(10.0, ((
            --elo_right - elo_left - CASE WHEN is_home_game THEN 100 ELSE 0 END) / 400.0)))
            elo_right - elo_left) / 400.0)))
    WHERE id = NEW.id
    AND is_playing IS NULL;

    RETURN NEW;
END;
$function$
;

CREATE OR REPLACE TRIGGER trg_update_expected_elo_score_trigger
AFTER UPDATE OF elo_left, elo_right ON public.games
FOR EACH ROW WHEN (OLD.elo_left IS DISTINCT FROM NEW.elo_left OR OLD.elo_right IS DISTINCT FROM NEW.elo_right)
EXECUTE FUNCTION public.trg_update_elo_expected_result();
