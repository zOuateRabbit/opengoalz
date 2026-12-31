# Bugs found in the engine

Found by reading the live functions on 30 December 2026. ✅ = fixed on 31
December 2026, by the `sql/migrations/20261231_*` files. Tests:
`tests/test_engine_scores.sql`, `test_staff.sql` and `test_retirement.sql`.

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

## 5. ✅ A club can't find another coach, nor a scout

Only players without a club retired (and the embodied ones), so nobody at a
club could take the job. No club had a scout. The 108 clubs without a coach
were those of the second world, which had no players at all.

- Fix: from 35 years old, players may retire each week and stay at their club
  (`players_handle_retirement`).

## 6. ✅ Smaller ones

- Naming another coach left `is_staff` on the former one.
- The mail about the death of a coach was never sent.
- Losing a coach cost 1,000, even if they died.
- The scout had no effect on scouting, only the coach did.
- The right back and right centre back used the numbers of the position next
  to theirs, in `players_calculate_player_weight`.
- History of the clubs: "Season 3Finished 2nd".
- Typos in mails, debug lines of `main_handle_clubs`.

## 7. Still there

- The salaries of the retired players of a club (`expenses_staff`) are paid, but
  missing from `expenses_total` in `main_handle_clubs`.
- When a club has negative cash, `main_handle_clubs` pays its players a negative
  salary.
- `sql/functions/main/main_handle_clubs_bulk.sql` is not the version that runs:
  it is `main_handle_clubs_loops.sql`.
