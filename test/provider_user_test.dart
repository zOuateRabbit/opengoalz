import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/provider_user.dart';

import 'rows.dart';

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
    await server.send(profileKey, [profileRow()]);
    await future;
    await server.send(clubsKey, [clubRow(1), clubRow(2)]);
  }

  testWidgets('updates do not open more subscriptions', (tester) async {
    await tester.runAsync(() async {
      await load(tester);
      expect(
          server.open, [...userSubscriptions, ...clubSubscriptions(1)]..sort());
      final opened = server.opened;
      for (var i = 0; i < 5; i++) {
        await server.send(profileKey, [profileRow()]);
        await server.send(clubsKey, [clubRow(1, cash: i), clubRow(2)]);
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
      await server.send(clubsKey, [clubRow(1, cash: 5), clubRow(2)]);
      expect(provider.user.selectedClub!.playersFavorite, same(favorites));
      await server.send(profileKey, [profileRow()]);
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
      await server.send(profileKey, [profileRow(defaultClub: 2)]);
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
      await server.send(profileKey, [profileRow(username: 'bob')]);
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
