import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/provider_user.dart';

/// Stands for the live rows of the server, and counts the open subscriptions
class FakeServer {
  final _controllers = <String, List<StreamController<Rows>>>{};
  int opened = 0;

  Stream<Rows> watch(String table, String column, Object value,
      {String? orderBy, bool ascending = false}) {
    final key = '$table $column=$value';
    late final StreamController<Rows> controller;
    controller = StreamController<Rows>(
        onCancel: () => _controllers[key]!.remove(controller));
    _controllers.putIfAbsent(key, () => []).add(controller);
    opened++;
    return controller.stream;
  }

  List<String> get open => [
        for (final entry in _controllers.entries)
          for (var i = 0; i < entry.value.length; i++) entry.key
      ]..sort();

  Future<void> send(String key, Rows rows) async {
    for (final controller in [..._controllers[key]!]) {
      controller.add(rows);
    }
    await pumpEventQueue();
  }

  Future<void> fail(String key) async {
    for (final controller in [..._controllers[key]!]) {
      controller.addError('no network');
    }
    await pumpEventQueue();
  }
}

Map<String, dynamic> profile({String username = 'ann', int? defaultClub = 1}) =>
    {
      'uuid_user': 'id-ann',
      'username': username,
      'created_at': '2026-01-01T00:00:00Z',
      'id_default_club': defaultClub,
      'last_username_update': null,
      'credits_available': 0,
      'date_delete': null,
      'date_last_credits_claim': null,
    };

Map<String, dynamic> club(int id, {int cash = 0}) => {
      for (final column in [
        'number_fans', 'pos_league', 'training_weight', //
        'expenses_training_applied', 'expenses_players', 'expenses_staff',
        'expenses_total', 'revenues_sponsors', 'revenues_total',
        'expenses_tax', 'league_points', 'league_goals_for',
        'league_goals_against', 'scouts_weight', 'expenses_scouts_applied',
        'expenses_transfers_done', 'revenues_transfers_done', 'elo_points',
        'expenses_players_ratio_target', 'expenses_players_ratio',
        'expenses_training_target', 'expenses_scouts_target',
        'revenues_sponsors_last_season', 'revenues_transfers_expected',
        'expenses_transfers_expected', 'number_players', 'id_league',
        'id_multiverse', 'id_country'
      ])
        column: 0,
      'id': id,
      'created_at': '2026-01-01T00:00:00Z',
      'username': 'ann',
      'name': 'Club $id',
      'cash': cash,
      'lis_last_results': <int>[],
      'id_games': <int>[],
      'can_update_name': false,
      'continent': 'Europe',
    };

const profileKey = 'profiles uuid_user=id-ann';
const clubsKey = 'clubs username=ann';

List<String> clubSubscriptions(int id) => [
      'mails id_club_to=$id',
      'players_favorite id_club=$id',
      'players_poaching id_club=$id',
    ];
const userSubscriptions = [
  clubsKey,
  'mails username_to=ann',
  'players username=ann',
  profileKey,
];

void main() {
  late FakeServer server;
  late UserSessionProvider provider;
  setUp(() {
    server = FakeServer();
    provider = UserSessionProvider(
        watch: server.watch, connectedUserId: () => 'id-ann');
  });

  Future<void> load(WidgetTester tester, {int? selectedIdClub}) async {
    await tester.pumpWidget(const SizedBox());
    final future = provider.providerFetchUser(
        tester.element(find.byType(SizedBox)),
        userId: 'id-ann',
        selectedIdClub: selectedIdClub);
    await server.send(profileKey, [profile()]);
    await future;
    await server.send(clubsKey, [club(1), club(2)]);
  }

  testWidgets('updates do not open more subscriptions', (tester) async {
    await tester.runAsync(() async {
      await load(tester);
      expect(
          server.open, [...userSubscriptions, ...clubSubscriptions(1)]..sort());
      final opened = server.opened;
      for (var i = 0; i < 5; i++) {
        await server.send(profileKey, [profile()]);
        await server.send(clubsKey, [club(1, cash: i), club(2)]);
      }
      expect(server.opened, opened);
      expect(provider.user.selectedClub!.clubData.cash, 4);
    });
  });

  testWidgets('an update of the profile or club keeps the rest',
      (tester) async {
    await tester.runAsync(() async {
      await load(tester);
      await server.send('players_favorite id_club=1', []);
      final favorites = provider.user.selectedClub!.playersFavorite;
      await server.send(clubsKey, [club(1, cash: 5), club(2)]);
      expect(provider.user.selectedClub!.playersFavorite, same(favorites));
      await server.send(profileKey, [profile()]);
      expect(provider.user.clubs, hasLength(2));
      expect(provider.user.selectedClub!.id, 1);
      expect(provider.user.selectedClub!.playersFavorite, same(favorites));
    });
  });

  testWidgets('another club can be selected', (tester) async {
    await tester.runAsync(() async {
      await load(tester);
      await load(tester, selectedIdClub: 2);
      expect(provider.user.selectedClub!.id, 2);
      expect(provider.user.clubs.map((club) => club.isCurrentlySelected),
          [false, true]);
      expect(
          server.open, [...userSubscriptions, ...clubSubscriptions(2)]..sort());
    });
  });

  testWidgets('a new default club is selected', (tester) async {
    await tester.runAsync(() async {
      await load(tester);
      await server.send(profileKey, [profile(defaultClub: 2)]);
      expect(provider.user.selectedClub!.id, 2);
      expect(
          server.open, [...userSubscriptions, ...clubSubscriptions(2)]..sort());
    });
  });

  testWidgets('a user without a club has none selected', (tester) async {
    await tester.runAsync(() async {
      await load(tester);
      await server.send(clubsKey, []);
      expect(provider.user.selectedClub, isNull);
      expect(server.open, [...userSubscriptions]..sort());
    });
  });

  testWidgets('a new username is followed', (tester) async {
    await tester.runAsync(() async {
      await load(tester);
      await server.send(profileKey, [profile(username: 'bob')]);
      expect(server.open, contains('clubs username=bob'));
      expect(server.open, isNot(contains(clubsKey)));
    });
  });

  testWidgets('stop closes everything', (tester) async {
    await tester.runAsync(() async {
      await load(tester);
      provider.stop();
      expect(server.open, isEmpty);
    });
  });

  testWidgets('a failure keeps the previous user, live', (tester) async {
    await tester.runAsync(() async {
      await load(tester);
      for (final action in [
        () => server.send('profiles username=zed', []),
        () => server.fail('profiles username=zed')
      ]) {
        final future = expectLater(
            provider.providerFetchUser(tester.element(find.byType(SizedBox)),
                userName: 'zed'),
            throwsA(anything));
        await action();
        await future;
      }
      expect(provider.user.username, 'ann');
      expect(
          server.open, [...userSubscriptions, ...clubSubscriptions(1)]..sort());
    });
  });

  testWidgets('a lost connection does not lose the user', (tester) async {
    await tester.runAsync(() async {
      await load(tester);
      await server.fail(profileKey);
      await server.fail(clubsKey);
      expect(provider.user.clubs, hasLength(2));
    });
  });
}
