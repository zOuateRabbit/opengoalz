import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/functions/season_calendar.dart';
import 'package:opengoalz/models/multiverse/multiverse.dart';

void main() {
  test('gives the same dates as the games created by the server', () {
    final start = DateTime.utc(2026, 10, 3, 20);
    final events = seasonCalendar(Multiverse(
      id: 1,
      name: 'Test',
      speed: 1,
      seasonNumber: 4,
      dateSeasonStart: start,
      dateHandling: start,
      dateSeasonEnd: start.add(const Duration(days: 98)),
      weekNumber: 1,
      dayNumber: 1,
      cashPrinted: 0,
      lastRun: start,
      error: null,
      dateDelete: null,
    ));
    DateTime dateOf(String name) =>
        events.firstWhere((event) => event.values.first == name).keys.first;

    expect(dateOf('Launch of the season 4'), start);
    expect(dateOf('Season 4 Game 1'), DateTime.utc(2026, 10, 10, 20));
    expect(dateOf('Season 4 Game 14'), DateTime.utc(2027, 1, 9, 20));
    expect(dateOf('Season 5 Game 1'), DateTime.utc(2027, 1, 16, 20));
    expect(
        dateOf('Launch of the season 5'), start.add(const Duration(days: 98)));
    expect(dateOf('Launch of the season 1'),
        start.subtract(const Duration(days: 3 * 98)));
    expect(events.length, 5 * 15);
  });
}
