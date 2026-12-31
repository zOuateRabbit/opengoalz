import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/live_query.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/events/event.dart';
import 'package:opengoalz/models/game/game_service.dart';
import 'package:opengoalz/models/league/league.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The leagues on the server
class LeagueService {
  LeagueService({SupabaseClient? client}) : _client = client ?? supabase;

  final SupabaseClient _client;

  /// The league with its games of a [season] (null: the current one), their
  /// events and the clubs that play them
  Future<League> fetchLeague(int idLeague, Profile user,
      {int? season, int? idSelectedClub}) async {
    if (season == null) {
      final row = await _client
          .from('leagues')
          .select('season_number')
          .eq('id', idLeague)
          .single();
      season = row['season_number'] as int;
    }
    final row = await _client
        .from('leagues')
        .select('*, games!games_id_league_fkey('
            '${GameService.joined}, game_events(*))')
        .eq('id', idLeague)
        .eq('games.season_number', season)
        .order('date_start', ascending: true, referencedTable: 'games')
        .single();
    final league = League.fromMap(row,
        idSelectedClub: idSelectedClub, selectedSeasonNumber: season);

    // One object by club: each game comes with its own copy
    final clubs = <int, Club>{};
    for (final map in row['games']) {
      final game = GameService.fromRow(map, idSelectedClub, user)
        ..events = [
          for (final event in map['game_events']) GameEvent.fromMap(event)
        ];
      if (game.idClubLeft != null) {
        game.leftClub =
            clubs.putIfAbsent(game.idClubLeft!, () => game.leftClub);
      }
      if (game.idClubRight != null) {
        game.rightClub =
            clubs.putIfAbsent(game.idClubRight!, () => game.rightClub);
      }
      league.games.add(game);
    }

    // The clubs of the first week are the ones of the league, the others only
    // play the qualification games
    final idsLeague = {
      for (final game
          in league.games.where((game) => game.weekNumber == 1)) ...[
        game.idClubLeft,
        game.idClubRight
      ]
    };
    league.clubsAll = clubs.values.toList()
      ..sort((a, b) => a.clubData.posLeague.compareTo(b.clubData.posLeague));
    league.clubsLeague =
        league.clubsAll.where((club) => idsLeague.contains(club.id)).toList();
    return league;
  }

  Stream<League> streamLeague(int idLeague, Profile user,
          {int? season, int? idSelectedClub}) =>
      liveQuery(
        fetch: () => fetchLeague(idLeague, user,
            season: season, idSelectedClub: idSelectedClub),
        watch: (onChange) => watchAll([
          watchIds(_client, 'games', 'id_league', [idLeague]),
          watchIds(_client, 'clubs', 'id_league', [idLeague]),
        ]).watch(onChange),
        // The games of a week end together: one request for all of them
        delay: const Duration(seconds: 3),
      );
}
