import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/models/game/game_service.dart';
import 'package:opengoalz/models/league/league_service.dart';

import 'fake_server.dart';
import 'rows.dart';

void main() {
  test('a game with its line-ups, events and stats', () async {
    final server = FakeServer([
      {
        ...gameRow(9, 1, 2, isPlaying: false),
        'games_teamcomp': [teamCompRow(4, 1, goalKeeper: 30)],
        'game_events': [eventRow(1, 9, idPlayer: 30)],
        'game_player_stats_best': [statsRow(1, 9, 30, 4)],
      },
      [playerRow(30)],
    ]);
    final game =
        await GameService(client: server.client).fetchGame(9, 1, annProfile);
    expect((game.description, game.leftClub.name, game.rightClub.name),
        ('Week 1', 'Club 1', 'Club 2'));
    expect(server.asked[1].queryParameters['id'], 'in.(30)');
    final event = game.events.single;
    expect((event.description, event.player!.id), ('A goal', 30));
    expect(event.player!.gamePlayerStatsBest!.stars, 4);
    expect(game.leftClub.selectedTeamComp!.getPlayerMapByName('Goal Keeper'),
        isNotNull);
  });

  test('the games of a season, and the line-ups without a game', () async {
    final server = FakeServer([
      {
        ...clubRow(1),
        'games_teamcomp': [
          teamCompRow(1, 1, week: 1),
          teamCompRow(2, 1, week: 2),
          teamCompRow(3, 1, season: 1, week: 2),
        ],
      },
      [gameRow(9, 1, 2), gameRow(10, null, 1, week: 3)],
    ]);
    final club = await GameService(client: server.client)
        .fetchClubGames(1, annProfile, season: 2);
    expect(server.asked[1].queryParameters['or'],
        '(id_club_left.eq.1,id_club_right.eq.1)');
    expect(server.asked[1].queryParameters['season_number'], 'eq.2');
    expect([for (final game in club.games) game.isLeftClubSelected],
        [true, false]);
    expect([for (final teamComp in club.teamComps) teamComp.id], [2]);
  });

  test('each game of a player has its own stats, the oldest first', () async {
    final server = FakeServer([
      {
        ...playerRow(30),
        'game_player_stats_best': [
          {...statsRow(1, 10, 30, 5), 'games': gameRow(10, 1, 2, week: 2)},
          {...statsRow(2, 9, 30, 3), 'games': gameRow(9, 1, 2)},
        ],
      }
    ]);
    final games = await GameService(client: server.client)
        .fetchPlayerGames(30, annProfile);
    expect([
      for (final game in games)
        (game.id, game.playerGameBestStats!.gamePlayerStatsBest!.stars)
    ], [
      (9, 3),
      (10, 5)
    ]);
    expect(server.asked.length, 1);
  });

  test('a league with its games and clubs', () async {
    final server = FakeServer([
      {'season_number': 2},
      {
        ...leagueRow(3),
        'games': [
          {
            ...gameRow(9, 1, 2),
            'game_events': [eventRow(1, 9)]
          },
          {...gameRow(10, 2, 7, week: 5), 'game_events': <Object>[]},
        ],
      },
    ]);
    final league = await LeagueService(client: server.client)
        .fetchLeague(3, annProfile, idSelectedClub: 1);
    expect(server.asked[1].queryParameters['games.season_number'], 'eq.2');
    expect(league.selectedSeasonNumber, 2);
    expect({for (final club in league.clubsAll) club.id}, {1, 2, 7});
    expect({for (final club in league.clubsLeague) club.id}, {1, 2});
    // The same object in every game
    expect(league.games[0].rightClub, same(league.games[1].leftClub));
    expect(league.games[0].events.length, 1);
  });
}
