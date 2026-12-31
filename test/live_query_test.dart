import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:opengoalz/functions/live_query.dart';
import 'package:opengoalz/models/club/club_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'rows.dart';

void main() {
  group('liveQuery', () {
    late Future<int> Function() fetch;
    late VoidCallback change;
    late int open;
    late List<Object> received;
    setUp(() {
      open = 0;
      received = [];
    });

    Stream<int> query() => liveQuery(
          fetch: () => fetch(),
          watch: (onChange) {
            open++;
            change = onChange;
            return () => open--;
          },
        );

    testWidgets('loads again after a change, until it is closed',
        (tester) async {
      int loads = 0;
      fetch = () async => ++loads;
      final subscription = query().listen(received.add);
      await tester.pump();
      expect(received, [1]);
      change();
      change();
      await tester.pump(const Duration(seconds: 1));
      expect(received, [1, 2]); // Both changes in one request
      change();
      subscription.cancel();
      await tester.pump(const Duration(seconds: 1));
      expect((loads, open), (2, 0));
    });

    testWidgets('a failure shows, but does not replace the data',
        (tester) async {
      fetch = () async => throw 'no network';
      final subscription =
          query().listen(received.add, onError: (Object e) => received.add(e));
      await tester.pump();
      expect(received, ['no network']);
      fetch = () async => 1;
      change();
      await tester.pump(const Duration(seconds: 1));
      fetch = () async => throw 'no network';
      change();
      await tester.pump(const Duration(seconds: 1));
      expect(received, ['no network', 1]);
      subscription.cancel();
    });

    testWidgets('watches what the data says', (tester) async {
      final watched = <Object>[];
      var ids = [1, 2];
      late VoidCallback change;
      final subscription = liveQuery(
        fetch: () async => ids,
        watchData: (ids) => (
          key: ids.join(','),
          watch: (onChange) {
            watched.add(ids);
            change = onChange;
            return () => watched.remove(ids);
          }
        ),
      ).listen(received.add);
      await tester.pump();
      change(); // The same rows: they are still watched
      await tester.pump(const Duration(seconds: 1));
      expect((received.length, watched.length), (2, 1));
      ids = [3];
      change();
      await tester.pump(const Duration(seconds: 1));
      expect(watched, [
        [3]
      ]);
      subscription.cancel();
      await tester.pump();
      expect(watched, isEmpty);
    });

    testWidgets('ignores a late answer', (tester) async {
      final delays = [5, 1];
      fetch = () async {
        final delay = delays.removeAt(0);
        await Future<void>.delayed(Duration(seconds: delay));
        return delay;
      };
      final subscription = query().listen(received.add);
      change();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 9));
      expect(received, [1]);
      subscription.cancel();
    });
  });

  test('the club, its league and its number of players in one request',
      () async {
    late Uri asked;
    final service = ClubService(
      client: SupabaseClient(
        'https://server.test',
        'key',
        httpClient: MockClient((request) async {
          asked = request.url;
          return http.Response(
            jsonEncode({
              ...clubRow(7),
              'number_players': 18,
              'players': [
                {'count': 17}
              ],
              'league': {
                'id': 3,
                'id_multiverse': 1,
                'season_number': 1,
                'continent': 'Europe',
                'level': 1,
                'number': 1,
                'id_upper_league': null,
                'id_lower_league': null,
                'is_finished': false,
                'name': 'League 1',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }),
      ),
    );
    final club = await service.fetchClub(7, annProfile);
    expect(asked.path, '/rest/v1/clubs');
    expect(asked.queryParameters, {
      'select': '*,league:leagues!clubs_id_league_fkey(*),'
          'players!players_id_club_fkey(count)',
      'players.date_retire': 'is.null',
      'id': 'eq.7',
    });
    expect((club.numberPlayers, club.league!.name), (17, 'League 1'));
  });
}
