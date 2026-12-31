import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/player_sort.dart';
import 'package:opengoalz/models/player/services/player_list_controller.dart';
import 'package:opengoalz/models/player/services/player_service.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final user = Profile.fromMap({
  'uuid_user': 'id-ann',
  'username': 'ann',
  'created_at': '2026-01-01T00:00:00Z',
  'id_default_club': null,
  'last_username_update': null,
  'credits_available': 0,
  'date_delete': null,
  'date_last_credits_claim': null,
});

Map<String, dynamic> playerRow(int id, {double keeper = 0, String? surname}) =>
    {
      for (final column in [
        'expenses_expected', 'expenses_payed', 'expenses_missed', //
        'expenses_missed_to_pay_in_priority', 'expenses_target',
        'training_points_used', 'defense', 'playmaking', 'passes', 'scoring',
        'freekick', 'winger', 'form', 'motivation', 'stamina', 'energy',
        'experience', 'performance_score_real', 'performance_score_theoretical',
        'loyalty', 'leadership', 'discipline', 'communication', 'aggressivity',
        'composure', 'teamwork', 'size', 'coef_coach', 'coef_scout',
        'user_points_available', 'user_points_used',
      ])
        column: 0,
      'id': id,
      'keeper': keeper,
      'surname': surname,
      'created_at': '2026-01-01T00:00:00Z',
      'date_birth': '2026-01-01T00:00:00Z',
      'date_arrival': '2026-01-01T00:00:00Z',
      'first_name': 'Ann',
      'last_name': 'Player$id',
      'id_multiverse': 1,
      'multiverse_speed': 1,
      'training_coef': [],
      'id_games_played': [],
      'notes': '',
      'notes_small': '',
      'is_staff': false,
    };

Player player(int id, {double keeper = 0, String? surname}) =>
    Player.fromMap(playerRow(id, keeper: keeper, surname: surname), user);

/// A server with the players 1 to [number], counting what is asked
class FakeServer {
  FakeServer(int number) : ids = [for (var i = 1; i <= number; i++) i];

  List<int> ids;
  bool isDown = false;
  final requests = <(int, int)>[];
  final watched = <List<int>>[];
  int open = 0;
  VoidCallback change = () {};

  late final list = PlayerListController(
    fetch: (offset, limit) async {
      requests.add((offset, limit));
      if (isDown) throw 'no network';
      return (
        players: [for (final id in ids.skip(offset).take(limit)) player(id)],
        total: ids.length,
      );
    },
    watch: (ids, onChange) {
      watched.add(ids);
      open++;
      change = onChange;
      return () => open--;
    },
  );

  List<int> get shown => [for (final player in list.players) player.id];
}

void main() {
  group('list', () {
    test('loads 50 at a time, up to the end', () async {
      final server = FakeServer(120);
      await server.list.reload();
      expect((server.shown.length, server.list.total), (50, 120));
      await server.list.loadMore();
      await server.list.loadMore();
      await server.list.loadMore();
      expect(server.shown, server.ids);
      expect(server.requests, [(0, 50), (50, 50), (100, 50)]);
    });

    test('no player twice when the server moves them', () async {
      final server = FakeServer(80);
      await server.list.reload();
      server.ids = [999, ...server.ids];
      await server.list.loadMore();
      expect(server.shown, [for (var i = 1; i <= 80; i++) i]);
    });

    test('the same next page is only asked once', () async {
      final server = FakeServer(120);
      await server.list.reload();
      await Future.wait([server.list.loadMore(), server.list.loadMore()]);
      expect(server.requests.length, 2);
      expect(server.shown.length, 100);
    });

    test('ignores the late answer of the previous search', () async {
      final server = FakeServer(120);
      await server.list.reload();
      final late = server.list.loadMore();
      server.ids = [7, 8];
      await server.list.reload(fromStart: true);
      await late;
      expect(server.shown, [7, 8]);
    });

    test('keeps the players when the connection is lost', () async {
      final server = FakeServer(120);
      await server.list.reload();
      server.isDown = true;
      await server.list.loadMore();
      expect((server.shown.length, server.list.error), (50, 'no network'));
      server.isDown = false;
      await server.list.reload();
      expect(server.list.error, isNull);
    });

    testWidgets('up to 100 results, follows the changes', (tester) async {
      final server = FakeServer(100);
      await server.list.reload();
      expect(server.watched.single, hasLength(50));
      server.ids = [1, 2];
      server.change();
      server.change();
      expect(server.requests.length, 1);
      await tester.pump(PlayerListController.liveDelay);
      expect(server.requests.length, 2); // Both changes in one request
      expect(server.shown, [1, 2]);
      expect(server.watched.last, [1, 2]);
      expect(server.open, 1);
      server.change();
      server.list.dispose();
      expect(server.open, 0);
      await tester.pump(PlayerListController.liveDelay);
      expect(server.requests.length, 2);
    });

    test('above 100 results, watches nothing', () async {
      final server = FakeServer(101);
      await server.list.reload();
      expect(server.watched, isEmpty);
    });
  });

  group('request', () {
    late Uri asked;
    final service = PlayerService(
      client: SupabaseClient(
        'https://server.test',
        'key',
        httpClient: MockClient((request) async {
          asked = request.url;
          return http.Response(
            jsonEncode([
              {
                ...playerRow(5),
                'transfers_bids': [
                  {
                    'id': 1,
                    'created_at': '2026-01-01T00:00:00Z',
                    'amount': 300,
                    'id_club': 9,
                    'id_player': 5,
                    'name_club': 'FC Test',
                  }
                ],
              }
            ]),
            206,
            headers: {
              'content-range': '50-50/51',
              'content-type': 'application/json',
            },
            request: request,
          );
        }),
      ),
    );

    test('one request with the filters, the sort, the page and the bids',
        () async {
      final criterias = PlayerSearchCriterias(
          idClub: [3], retired: false, lastName: 'mar', onTransferList: true)
        ..stats['keeper'] = const RangeValues(20, 60);
      final found = await service.fetchPlayers(criterias, user,
          sort: const PlayerSort(PlayerSortField.keeper, isAscending: false),
          offset: 50,
          limit: 50);
      expect(asked.queryParametersAll, {
        'select': ['*,transfers_bids(*)'],
        'id_club': ['in.(3)'],
        'date_retire': ['is.null'],
        'date_bid_end': ['not.is.null'],
        'last_name': ['ilike.%mar%'],
        'keeper': ['gte.20.0', 'lte.60.0'],
        'order': ['keeper.desc.nullslast,id.asc.nullslast'],
        'transfers_bids.order': ['created_at.asc.nullslast'],
        'offset': ['50'],
        'limit': ['50'],
      });
      expect(found.total, 51);
      expect(found.players.single.transferBids.single.amount, 300);
    });

    test('the usual order: the end of the sale, or the youngest', () async {
      await service.fetchPlayers(
          PlayerSearchCriterias(onTransferList: true), user,
          offset: 0, limit: 50);
      expect(asked.queryParameters['order'], startsWith('date_bid_end.asc'));
      await service.fetchPlayers(PlayerSearchCriterias(), user,
          offset: 0, limit: 50);
      expect(asked.queryParameters['order'], startsWith('date_birth.desc'));
    });
  });

  test('a copy of the criterias leaves the first ones as they are', () {
    final criterias = PlayerSearchCriterias(idClub: [3], retired: false)
      ..defaultMaxAge = 99
      ..selectedMaxAge = 40;
    final copy = criterias.copy();
    expect(copy.idClub, [3]);
    expect((copy.retired, copy.selectedMaxAge), (false, 40.0));
    copy
      ..onTransferList = true
      ..selectedMinAge = 30
      ..stats['keeper'] = const RangeValues(20, 60);
    expect(criterias.onTransferList, isFalse);
    expect(criterias.selectedMinAge, 15);
    expect(criterias.stats['keeper'], isNull);
  });

  test('sorts on screen, the players without a value last', () {
    final players = [
      player(1, keeper: 5),
      player(2, keeper: 9, surname: 'B'),
      player(3, keeper: 7, surname: 'A'),
    ];
    List<int> sorted(PlayerSortField field, bool isAscending) => [
          for (final player
              in players
                ..sort(PlayerSort(field, isAscending: isAscending).compare))
            player.id
        ];
    expect(sorted(PlayerSortField.keeper, false), [2, 3, 1]);
    expect(sorted(PlayerSortField.surname, true), [3, 2, 1]);
    expect(sorted(PlayerSortField.surname, false), [2, 3, 1]);
  });
}
