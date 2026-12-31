import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/models/teamcomp/teamcomp_service.dart';

import 'fake_server.dart';
import 'rows.dart';

Map<String, dynamic> _order(int id, int idTeamComp, int? minute) => {
      'id': id,
      'created_at': '2026-01-01T00:00:00Z',
      'id_teamcomp': idTeamComp,
      'id_player_out': 30,
      'id_player_in': 31,
      'minute': minute,
    };

void main() {
  test('the line-ups of a season, with their players and orders', () async {
    final server = FakeServer([
      {
        ...clubRow(1),
        'games_teamcomp': [
          {
            ...teamCompRow(1, 1, season: 0, goalKeeper: 30),
            'game_orders': <Object>[]
          },
          {
            ...teamCompRow(2, 1, goalKeeper: 30),
            'game_orders': [_order(1, 2, 80), _order(2, 2, 60)]
          },
        ],
      },
      [playerRow(30)],
    ]);
    final club = await TeamCompService(client: server.client)
        .fetchTeamComps(1, 2, annProfile);
    expect(server.asked[0].queryParameters['games_teamcomp.season_number'],
        'in.(0,2)');
    expect(server.asked[1].queryParameters['id'], 'in.(30)');
    expect(club.defaultTeamComps.single.id, 1);
    expect([for (final order in club.teamComps.single.subs) order.minute],
        [60, 80]);
    expect(
        club.teamComps.single.playersWithPosition
            .where((position) => position.player != null)
            .length,
        1);
  });

  test('a line-up hidden by the server', () async {
    final service = TeamCompService(client: FakeServer([<Object>[]]).client);
    expect(service.fetchTeamComp(1, annProfile),
        throwsA(contains('Only the team manager')));
  });

  test('no line-up for the week', () async {
    final server = FakeServer([
      {...clubRow(1), 'games_teamcomp': <Object>[]}
    ]);
    final club = await TeamCompService(client: server.client)
        .fetchTeamCompOfWeek(1, 2, 3, annProfile);
    expect((club.selectedTeamComp, server.asked.length), (null, 1));
  });
}
