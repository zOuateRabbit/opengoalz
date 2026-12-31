import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/models/club/club_service.dart';
import 'package:opengoalz/models/player/services/player_service.dart';
import 'package:opengoalz/models/profile_service.dart';

import 'fake_server.dart';
import 'rows.dart';

Map<String, dynamic> _bid(int id, int idPlayer, {int? club}) => {
      'id': id,
      'created_at': '2026-01-01T00:00:00Z',
      'amount': 100 * id,
      'id_club': 5,
      'id_player': idPlayer,
      'name_club': 'Club 5',
      if (club != null) 'club': clubRow(club),
    };

void main() {
  test('the player, their club, world and bids in one request', () async {
    final server = FakeServer([
      {
        ...playerRow(1),
        'id_club': 7,
        'club': clubRow(7),
        'multiverses': {
          'id': 1,
          'name': 'World',
          'speed': 1,
          'season_number': 1,
          'date_season_start': '2026-01-01T00:00:00Z',
          'date_handling': '2026-01-01T00:00:00Z',
          'date_season_end': '2026-01-01T00:00:00Z',
          'week_number': 1,
          'day_number': 1,
          'cash_printed': 0,
          'last_run': '2026-01-01T00:00:00Z',
        },
        'transfers_bids': [_bid(1, 1, club: 4), _bid(2, 1, club: 5)],
      }
    ]);
    final player =
        await PlayerService(client: server.client).fetchPlayer(1, annProfile);
    expect((player.club!.name, player.multiverse!.name), ('Club 7', 'World'));
    expect(player.transferBids.last.club!.name, 'Club 5');
    expect(server.asked.length, 1);
  });

  test('the transfers of a club, without a player twice', () async {
    Map<String, dynamic> row(int id, {int? club}) => {
          ...playerRow(id),
          'id_club': club,
          'club': club == null ? null : clubRow(club),
          'transfers_bids': [_bid(1, id)],
        };
    final server = FakeServer([
      [row(1), row(2, club: 5)],
      [row(2, club: 5), row(3, club: 5)],
    ]);
    final players = await PlayerService(client: server.client)
        .fetchTransfers(5, annProfile);
    expect([for (final player in players) player.id], [1, 2, 3]);
    expect((players[0].club, players[1].club!.id), (null, 5));
    expect(server.asked[0].queryParameters['own_bids.id_club'], 'eq.5');
    expect(server.asked[1].queryParameters['date_bid_end'], 'not.is.null');
  });

  test('no request without players', () async {
    final server = FakeServer([]);
    expect(
        await PlayerService(client: server.client).fetchByIds([], annProfile),
        isEmpty);
  });

  test('the staff of a club, with nobody as scout', () async {
    final server = FakeServer([
      {...clubRow(5), 'coach': playerRow(3), 'scout': null}
    ]);
    final club =
        await ClubService(client: server.client).fetchStaff(5, annProfile);
    expect((club.coach!.id, club.scout), (3, null));
  });

  test('a user with their clubs and players', () async {
    final server = FakeServer([
      [
        {
          ...profileRow(username: 'bob'),
          'clubs': [clubRow(5)],
          'players': [playerRow(3)],
        }
      ],
      <Object>[],
    ]);
    final service = ProfileService(client: server.client);
    final user = await service.fetchProfile('username', 'bob', annProfile);
    expect((user!.clubs.single.id, user.playersIncarnated.single.id), (5, 3));
    expect(await service.fetchProfile('username', 'eve', annProfile), null);
  });
}
