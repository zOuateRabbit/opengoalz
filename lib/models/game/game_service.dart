import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/live_query.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/events/event.dart';
import 'package:opengoalz/models/game/class/game.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/services/player_service.dart';
import 'package:opengoalz/models/playerStatsBest.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/models/teamcomp/teamComp.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The games on the server.
///
/// They are played at once on the server: a game changes when it starts and when
/// it ends, so it is enough to watch the games, not their events.
class GameService {
  GameService({SupabaseClient? client}) : _client = client ?? supabase;

  final SupabaseClient _client;

  /// What to ask with a game: its description and its clubs
  static const joined = '*, games_description(description), '
      'left:clubs!games_id_club_left_fkey(*), '
      'right:clubs!games_id_club_right_fkey(*)';

  /// A game from a row asked with [joined]
  static Game fromRow(
      Map<String, dynamic> row, int? idSelectedClub, Profile user) {
    final game = Game.fromMap(row, idSelectedClub)
      ..description = row['games_description']['description'];
    if (row['left'] != null) game.leftClub = Club.fromMap(row['left'], user);
    if (row['right'] != null) game.rightClub = Club.fromMap(row['right'], user);
    return game;
  }

  /// The game with its clubs, line-ups, events and stats, then the players of
  /// its line-ups
  Future<Game> fetchGame(int idGame, int? idSelectedClub, Profile user) async {
    final row = await _client
        .from('games')
        .select('$joined, games_teamcomp!games_teamcomp_id_game_fkey(*), '
            'game_events(*, game_events_type(description)), '
            'game_player_stats_best(*)')
        .eq('id', idGame)
        .order('id', ascending: true, referencedTable: 'game_events')
        .single();
    final game = fromRow(row, idSelectedClub, user);

    final teamComps = [
      for (final teamComp in row['games_teamcomp']) TeamComp.fromMap(teamComp)
    ];
    for (final teamComp in teamComps) {
      if (teamComp.idClub == game.idClubLeft) {
        game.leftClub.selectedTeamComp = teamComp;
      } else if (teamComp.idClub == game.idClubRight) {
        game.rightClub.selectedTeamComp = teamComp;
      }
    }

    // Asked by id, as they can have changed club since the game
    final players = await PlayerService(client: _client).fetchByIds(
        {
          for (final teamComp in teamComps)
            ...teamComp.playersIdToListOfInt().whereType<int>()
        }.toList(),
        user);
    for (final teamComp in teamComps) {
      teamComp.initPlayers(players);
    }

    final playersById = {for (final player in players) player.id: player};
    game.events = [
      for (final event in row['game_events'])
        GameEvent.fromMap(event)
          ..description = event['game_events_type']?['description'] ??
              'ERROR: Description not found'
    ];
    for (final event in game.events) {
      event.player = playersById[event.idPlayer];
      event.player2 = playersById[event.idPlayer2];
      event.player3 = playersById[event.idPlayer3];
    }

    if (game.isPlaying == false) {
      for (final map in row['game_player_stats_best']) {
        final stats = GamePlayerStatsBest.fromMap(map);
        playersById[stats.idPlayer]?.gamePlayerStatsBest = stats;
      }
    }
    return game;
  }

  Stream<Game> streamGame(int idGame, int? idSelectedClub, Profile user) =>
      liveQuery(
        fetch: () => fetchGame(idGame, idSelectedClub, user),
        watch: watchEqual(_client, 'games', 'id', idGame),
      );

  /// The club with its games of a season (null: the current one), and its
  /// line-ups for the weeks without a game
  Future<Club> fetchClubGames(int idClub, Profile user, {int? season}) async {
    final row = await _client
        .from('clubs')
        .select('*, games_teamcomp!games_teamcomp_id_club_fkey(*)')
        .eq('id', idClub)
        .isFilter('games_teamcomp.id_game', null)
        .single();
    final club = Club.fromMap(row, user);

    final request = _client.from('games').select(joined);
    final rows = await (season == null
            ? request.inFilter('id', club.idGames)
            : request
                .or('id_club_left.eq.$idClub,id_club_right.eq.$idClub')
                .eq('season_number', season))
        .order('date_start', ascending: true);
    club.games = [for (final row in rows) fromRow(row, idClub, user)];
    if (season == null && club.games.isEmpty) {
      throw Exception(
          'No games found for club with id $idClub for the current season');
    }

    final seasonShown = season ?? club.games.first.seasonNumber;
    final weeksWithGame = {for (final game in club.games) game.weekNumber};
    club.teamComps = [
      for (final map in row['games_teamcomp']) TeamComp.fromMap(map)
    ]
        .where((teamComp) =>
            teamComp.seasonNumber == seasonShown &&
            !weeksWithGame.contains(teamComp.weekNumber))
        .toList();
    return club;
  }

  Stream<Club> streamClubGames(int idClub, Profile user, {int? season}) =>
      liveQuery(
        fetch: () => fetchClubGames(idClub, user, season: season),
        watch: watchEqual(_client, 'clubs', 'id', idClub),
        watchData: (club) =>
            watchIds(_client, 'games', 'id', club.games.map((game) => game.id)),
      );

  /// The games a player played, with their stats in each one
  Future<List<Game>> fetchPlayerGames(int idPlayer, Profile user) async {
    final row = await _client
        .from('players')
        .select('*, game_player_stats_best(*, games($joined))')
        .eq('id', idPlayer)
        .single();
    final games = <Game>[];
    for (final map in row['game_player_stats_best']) {
      final stats = GamePlayerStatsBest.fromMap(map);
      games.add(fromRow(map['games'], null, user)
        // A player for each game, as each one has its own stats
        ..playerGameBestStats =
            (Player.fromMap(row, user)..gamePlayerStatsBest = stats)
        ..isLeftClubSelected = stats.isLeftClubPlayer);
    }
    return games..sort((a, b) => a.dateStart.compareTo(b.dateStart));
  }

  Stream<List<Game>> streamPlayerGames(int idPlayer, Profile user) => liveQuery(
        fetch: () => fetchPlayerGames(idPlayer, user),
        watch: watchEqual(
            _client, 'game_player_stats_best', 'id_player', idPlayer),
      );
}
