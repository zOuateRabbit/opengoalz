# Bugs found in the engine

Found by reading the live functions on 30 December 2026. 1 to 3 were fixed on
31 December 2026 (`sql/migrations/20261231_fix_engine_scores.sql`, test:
`tests/test_engine_scores.sql`). The others are still there.

## 1. ✅ The performance score mixes up the stats

`trigger_players_stats_update_recalculate_all` gives the stats in the order
keeper, defense, **playmaking, passes, scoring, freekick, winger**, but
`players_calculate_player_weight` expects keeper, defense, **passes,
playmaking, winger, scoring, freekick**. Scoring counts as winger play and free
kicks as scoring.

- Effect: wrong scores on the players, and the automatic line-ups choose the
  wrong ones. 358 of the 1,835 players in a club move in or out of its best 11.
- Fix: the right order in the 2 arrays, then one update of all the players.

## 2. ✅ Centre backs created with an impossible playmaking

`players_create_player`: `loc_tmp * 10 * random()` instead of
`loc_tmp + 10 * random()`, for shirt numbers 4, 5 and 14.

- Effect: 231 players of 105 clubs above 100 in playmaking, up to 576. They
  dominate the midfield and ask for a huge salary.
- Fix: the `+`. The 417 existing players above 100 (free ones included) got
  their passes - 10, what the right formula gives on average.

## 3. ✅ Poached players give no discount

`transfers_handle_transfers` resets the affinity to 0 before using it to lower
the salary.

- Fix: the reset comes after the update of the player. The affinity counts from
  0 to 100, so that the salary always stays above 0.

## 4. No more free club: the last user can't take one over

`club_handle_new_user_asignement` calls `handle_season_main()`, which doesn't
exist, when the last free club of the lowest division is taken. It also counts
the free clubs of multiverse 1 only, and sets the week of the multiverse back
to 1.

- Fix: to be designed, it opens the next division.

## 5. A club can't find a second coach

Only players without a club retire (and the embodied ones). Once the coach of
the start has died, nobody in the club can replace them. No club has a scout,
and only half of them have a coach.

- Fix: a rule to decide, such as players over 35 retiring at their club.

## 6. Smaller ones

- Naming another coach leaves `is_staff` on the former one.
- `trigger_players_handle_death` removes the coach before looking for the club
  to warn: the mail is never sent. Its title says "caoch".
- Losing a coach costs 1,000, even if they died.
- Left back and right back are not symmetrical in
  `players_calculate_player_weight`: the left one attacks much more.
- History of the clubs: "Season 3Finished 2nd", without ": ", in
  `simulate_game_set_is_played`.
- `main_handle_clubs`: debug lines left for club 3577, and comments that say
  1% for the tax, which is 5%.
- Typos in mails: "Souts", "Outbided", "You have payed".
- `sql/functions/main/main_handle_clubs_bulk.sql` is not the version that runs.
