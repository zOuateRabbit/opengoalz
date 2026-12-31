# Bugs found in the engine

Found by reading the live functions on 30 December 2026. ✅ = fixed on 31
December 2026, by the `sql/migrations/20261231_*` files. Tests:
`tests/test_engine_scores.sql`, `test_staff.sql`, `test_retirement.sql`,
`test_club_finances.sql` and `test_new_division.sql`.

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

## 4. ✅ The last free club could not be taken

`club_handle_new_user_asignement` called `handle_season_main()`, which was split
into the `main_*` functions in November 2024.

- Fix: the user gets the club, and the game loop opens the division below, on that
  continent only (`leagues_open_new_divisions`). The time doesn't change: the
  games that should already have been played are simulated, 6 per league each
  minute. After week 10, the new division joins the promotions the next season.
- `simulate_game_speedy`, for the games more than a day late, was broken: it wrote
  to a deleted column, which would have stopped the world. The late games now use
  `simulate_game_main`, and nothing calls it any more.

## 5. ✅ A club can't find another coach, nor a scout

Only players without a club retired (and the embodied ones), so nobody at a
club could take the job. No club had a scout. The 108 clubs without a coach
were those of the second world, which had no players at all.

- Fix: from 35 years old, players may retire each week and stay at their club
  (`players_handle_retirement`).
- The clubs without a manager save up the 1,000 before spending on training, then
  name their retired players. Those who have no place after a season leave.

## 6. ✅ Smaller ones

- Naming another coach left `is_staff` on the former one.
- The mail about the death of a coach was never sent.
- Losing a coach cost 1,000, even if they died.
- The scout had no effect on scouting, only the coach did.
- The right back and right centre back used the numbers of the position next
  to theirs, in `players_calculate_player_weight`.
- History of the clubs: "Season 3Finished 2nd".
- Typos in mails, debug lines of `main_handle_clubs`.

## 7. ✅ Weekly finances of the clubs

- The salaries of the staff were paid, but missing from `expenses_total`.
- A club in debt paid negative salaries and budgets, which brought its cash back
  to 0. It now pays nothing, and still owes the salaries.

## Good to know

- `sql/functions/main/main_handle_clubs_bulk.sql` is not the version that runs:
  it is `main_handle_clubs_loops.sql`.
- The world "Every 3 hours" is stopped since 31 December 2026: its clubs lost all
  their players between March and July: a year of age lasts 1.75 days there, and
  they died of old age (70 to 74) without being replaced. Since the retirement at
  the club (number 5), a youngster replaces them long before that. The game loop skips a world
  whose `multiverses.error` is not empty.
