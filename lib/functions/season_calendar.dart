import 'package:opengoalz/models/multiverse/multiverse.dart';

/// Start of each season and of each of its 14 games, from the next season back
/// to the first one.
///
/// [Multiverse.dateSeasonStart] is the start of the current season. The game of
/// a week is played at the end of it: game 1 is one week after the start.
List<Map<DateTime, String>> seasonCalendar(Multiverse multiverse) {
  const weeksPerSeason = 14;
  final week = Duration(hours: 24 * 7 ~/ multiverse.speed);
  final events = <Map<DateTime, String>>[];

  for (int season = multiverse.seasonNumber + 1; season >= 1; season--) {
    final start = multiverse.dateSeasonStart
        .add(week * weeksPerSeason * (season - multiverse.seasonNumber));
    events.add({start: 'Launch of the season $season'});
    for (int game = 1; game <= weeksPerSeason; game++) {
      events.add({start.add(week * game): 'Season $season Game $game'});
    }
  }
  return events;
}
