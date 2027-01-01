# AGENTS.md

OpenGoalz: an open-source online football management game. Flutter client,
and a game engine written in PL/pgSQL inside a self-hosted Supabase. See
[README.md](README.md) and [docs/SETUP.md](docs/SETUP.md).

## Layout

| Folder | What |
|---|---|
| `lib/` | The Flutter app. It reads and writes the database directly, through `operationInDB` (`lib/postgresql_requests.dart`) |
| `sql/functions/`, `sql/triggers/`, `sql/users/` | The game engine: the source of each function, one per file |
| `sql/migrations/` | What was applied to the database, in order. Applied by hand |
| `sql/archive/` | Functions removed from the database, kept to read them: not to run |
| `sql/dump/` | Schema dump of January 2026: out of date, the live database is right |
| `tests/` | SQL tests. `test/` has the Dart ones |

The website is on Vercel, deployed at each push to `main`. A new version in
`pubspec.yaml` pushed to `main` also releases the Windows, Linux and Android
apps.

## Database rules

- `main_cron()` runs every minute as `postgres`, the owner of the tables: row
  level security doesn't apply to it. An error in it stops the multiverse
  until `multiverses.error` is cleared.
- **Everything is closed by default.** A new table needs row level security,
  policies and a `GRANT` of the exact columns the app changes. A function that the app calls needs a
  `GRANT ... TO authenticated`, `SECURITY DEFINER`, a fixed `search_path`, and
  a check of who is calling (`sql/functions/security/security_checks.sql`).
- Never trust an id or username sent by the app: use `auth.uid()`.
- Released apps keep calling the database: changing a function's name or
  parameters breaks them until players update.
- Edit the function's file, then write a migration that includes it with
  `\ir`. Try it in a transaction that is rolled back, together with its test,
  before applying it.
- A record is `IS NOT NULL` only if *all* its columns are: test its `id`.

## Dart checks

`.github/workflows/checks.yml` runs them on every push. `flutter pub get`
comes first: without it, `dart format` uses another style.

```bash
flutter pub get
dart format lib test
flutter analyze --no-fatal-infos
flutter test
```

`test/pages/` opens every page and tab with sample data
(`test/sample_server.dart`), on a phone in dark and on a computer in light:
nothing may overflow or crash. A new page goes in the list of `all_pages.dart`.
To look at them: `PICTURES=<folder> flutter test test/pages` (the folder must
exist; shadows are black in these pictures, not in the app).

## User interface

- Colours, app bar, dialogs and tabs come from `lib/app_theme.dart`: no fixed
  black, white or grey in a page, it would not be readable in one of the themes.
- In a page: `PageTitle` (title and club on two lines), `MaxWidthContainer`,
  `ErrorWithBackButton` when the whole page failed, `ErrorTextWidget` inside it.
- On a card: `SmallIconButton`, always with a tooltip.
- A long text in a `Row` goes in `Expanded` or `Flexible`. `Text.rich` and
  `DefaultTextStyle.merge`, not `RichText` and `DefaultTextStyle`: these lose the font.
- What loads inside a `ListTile` has its final height from the start: the
  border of the tile does not follow.
- Buttons of a dialog go directly in `actions`, not in a `Row`. The dialog is
  closed only when `operationInDB` returned true.
- Controllers belong to a `State`, which disposes them, not to `build`.
- The game says "line-up"; the code and the database say `teamcomp`.

## SQL tests

Each file in `tests/security/`, and the ones of `tests/` below, makes its
own data, rolls everything back and ends with `PASS`. Run them as
`supabase_admin` after each change to the database:

```bash
psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 -f tests/security/test_1_visitors.sql
```

In `tests/`: `test_transfer_winner.sql`, `test_first_club_free.sql`,
`test_players_leaving.sql`, `test_engine_scores.sql`, `test_staff.sql`,
`test_retirement.sql`, `test_club_finances.sql`, `test_substitutions.sql`,
`test_player_count.sql`, `test_unpaid_salary.sql`, `test_clean_data.sql`,
`test_player_scores.sql`, `test_result_texts.sql`,
`test_line_up_repair.sql`, `test_cup_schedule.sql`,
`test_sales_without_bids.sql` and
`test_new_division.sql` (1 minute).
`tests/test_main_handle_clubs.sql` is older and depends on a given club.

Before rewriting `simulate_game_main`, `simulate_game_set_is_played` or
`transfers_handle_transfers` without changing what they do, run
`tests/test_same_results.sql` with the new file (25 seconds): it plays the same
situations with the live and the new version, and compares every table.

```bash
psql -U supabase_admin -d postgres -v ON_ERROR_STOP=1 -v new=<file> -f tests/test_same_results.sql
```

Several files: join them in a temporary one. Never give it a migration: its
`COMMIT` would keep everything.

## Status

1. Database security:
   1. ✅ Visitors without an account: no writes, no functions
   2. ✅ Functions: only those of the app, for the user's own clubs and players
   3. ✅ `clubs` and `players`: only the user's own, and only some columns
   4. ✅ Line-ups, orders, favorites, poaching, offers, bids;
      line-ups hidden until the game
   5. ✅ Mails, chat, profiles; login by email only; free credits with a limit;
      emails only in `auth.users`
2. Other bugs: ✅ transfer winner and bid refunds, ✅ chat names,
   ✅ login with a hyphen in the email's domain, ✅ forgotten password
3. ✅ Dart format, lint and tests, run on every push. Later: the minor lint
   remarks (about 100), mostly file and class names
4. ✅ Live subscriptions: opened once, and closed. In `build`, use `LiveBuilder`,
   never `supabase...stream()` directly
   A page loads with one joined request in a service (`club_service.dart`,
   `game_service.dart`...), and `liveQuery` repeats it when a watched row changes.
   Never chain streams. `.stream()` only for a single table that is always live
   (chat, connected user). Long lists: the player search
   (`player_list_controller.dart`)
5. ✅ Substitutions: ordered in the app, played by the match engine; the clubs
   without a manager make their own
6. ✅ Two notes on an embodied player: one for the club, one for its user
7. ✅ Bugs of the engine: list and fixes in `docs/ENGINE_BUGS.md`
