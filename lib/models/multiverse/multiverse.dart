import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/live_query.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Multiverse {
  final int id;
  final String name;
  final int speed;
  final int seasonNumber;
  final DateTime dateSeasonStart;
  final DateTime dateHandling;
  final DateTime dateSeasonEnd;
  final int weekNumber;
  final int dayNumber;
  final int cashPrinted;
  final DateTime lastRun;
  final String? error;
  final DateTime? dateDelete;

  Multiverse({
    required this.id,
    required this.name,
    required this.speed,
    required this.seasonNumber,
    required this.dateSeasonStart,
    required this.dateHandling,
    required this.dateSeasonEnd,
    required this.weekNumber,
    required this.dayNumber,
    required this.cashPrinted,
    required this.lastRun,
    required this.error,
    required this.dateDelete,
  });

  factory Multiverse.fromMap(Map<String, dynamic> map) {
    return Multiverse(
      id: map['id'],
      name: map['name'],
      speed: map['speed'],
      seasonNumber: map['season_number'],
      dateSeasonStart: DateTime.parse(map['date_season_start']).toLocal(),
      dateHandling: DateTime.parse(map['date_handling']).toLocal(),
      dateSeasonEnd: DateTime.parse(map['date_season_end']).toLocal(),
      weekNumber: map['week_number'],
      dayNumber: map['day_number'],
      cashPrinted: map['cash_printed'],
      lastRun: DateTime.parse(map['last_run']).toLocal(),
      error: map['error'],
      dateDelete: map['date_delete'] != null
          ? DateTime.parse(map['date_delete']).toLocal()
          : null,
    );
  }

  static Future<Multiverse?> fetch(int id) async {
    final map =
        await supabase.from('multiverses').select().eq('id', id).maybeSingle();
    return map == null ? null : Multiverse.fromMap(map);
  }

  /// Use this with LiveBuilder for live updates
  static Stream<Multiverse?> streamFromId(int id) => liveQuery(
        fetch: () => fetch(id),
        watch: (onChange) => watchRows(
            supabase,
            'multiverses',
            PostgresChangeFilter(
                type: PostgresChangeFilterType.eq, column: 'id', value: id),
            onChange),
      );

  /// All the worlds, live
  static Stream<List<Multiverse>> streamAll() => liveQuery(
        fetch: () async {
          final rows = await supabase.from('multiverses').select();
          return rows.map(Multiverse.fromMap).toList();
        },
        watch: (onChange) => watchRows(supabase, 'multiverses', null, onChange),
      );
}
