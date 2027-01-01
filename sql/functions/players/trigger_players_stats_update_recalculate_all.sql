-- DROP FUNCTION public.trigger_players_stats_update_recalculate_all();

-- Fills in the values calculated from the stats of a player, before the player
-- is saved: one write instead of two
CREATE OR REPLACE FUNCTION public.trigger_players_stats_update_recalculate_all()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN

-- (the order of the stats is the one of players_calculate_player_weight)
NEW.performance_score_real := players_calculate_player_best_weight(
    ARRAY[
        NEW.keeper, NEW.defense, NEW.passes, NEW.playmaking, NEW.winger, NEW.scoring, NEW.freekick,
        NEW.motivation, NEW.form, NEW.experience, 100, NEW.stamina
    ]
);
NEW.performance_score_theoretical := players_calculate_player_best_weight(
    ARRAY[
        NEW.keeper, NEW.defense, NEW.passes, NEW.playmaking, NEW.winger, NEW.scoring, NEW.freekick,
        100, 100, NEW.experience, 100, 100
    ]
);

-- Before coef_coach and coef_scout: it uses the ones from before this change
NEW.expenses_target := FLOOR(
    50 +
    1 * calculate_age((SELECT speed FROM multiverses WHERE id = NEW.id_multiverse), NEW.date_birth) +
    GREATEST(NEW.keeper, NEW.defense, NEW.playmaking, NEW.passes, NEW.winger, NEW.scoring, NEW.freekick) / 2 +
    (NEW.keeper + NEW.defense + NEW.passes + NEW.playmaking + NEW.winger + NEW.scoring + NEW.freekick) / 4 +
    (NEW.coef_coach + NEW.coef_scout) / 2
);
NEW.coef_coach := FLOOR(
    (NEW.loyalty + 2 * NEW.leadership + 2 * NEW.discipline + 2 * NEW.communication + 2 * NEW.composure + NEW.teamwork) / 10
);
NEW.coef_scout := FLOOR(
    (2 * NEW.loyalty + NEW.leadership + NEW.discipline + 3 * NEW.communication + 2 * NEW.composure + NEW.teamwork) / 10
);

RETURN NEW;
END;
$function$
;

-- Create the trigger (for a new player, it runs after player_creation_trigger,
-- which sets the experience: the order is the one of the names). Replaced, not
-- dropped: the players can still be read meanwhile
CREATE OR REPLACE TRIGGER trg_update_performance_score
BEFORE INSERT OR UPDATE OF
    keeper,
    defense,
    playmaking,
    passes,
    scoring,
    freekick,
    winger,
    motivation,
    form,
    stamina,
    experience,
    loyalty,
    leadership,
    discipline,
    communication,
    composure,
    teamwork
ON players
FOR EACH ROW
EXECUTE FUNCTION public.trigger_players_stats_update_recalculate_all();
