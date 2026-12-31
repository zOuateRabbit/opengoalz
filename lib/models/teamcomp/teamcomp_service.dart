import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/live_query.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/player/services/player_service.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/models/subs.dart';
import 'package:opengoalz/models/teamcomp/teamComp.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The line-ups on the server, with their players and substitution orders
class TeamCompService {
  TeamCompService({SupabaseClient? client}) : _client = client ?? supabase;

  final SupabaseClient _client;

  static const _withLineUps =
      '*, games_teamcomp!games_teamcomp_id_club_fkey(*, game_orders(*))';

  /// The club with its default line-ups and the ones of a [season]
  Future<Club> fetchTeamComps(int idClub, int season, Profile user) async {
    final row = await _client
        .from('clubs')
        .select(_withLineUps)
        .eq('id', idClub)
        .inFilter('games_teamcomp.season_number', [0, season])
        .order('week_number',
            ascending: true, referencedTable: 'games_teamcomp')
        .single();
    final teamComps = await _withPlayers(row['games_teamcomp'], user);
    return Club.fromMap(row, user)
      ..defaultTeamComps = [
        for (final teamComp in teamComps)
          if (teamComp.seasonNumber == 0) teamComp
      ]
      ..teamComps = [
        for (final teamComp in teamComps)
          if (teamComp.seasonNumber != 0) teamComp
      ];
  }

  Stream<Club> streamTeamComps(int idClub, int season, Profile user) =>
      liveQuery(
        fetch: () => fetchTeamComps(idClub, season, user),
        watch: watchEqual(_client, 'games_teamcomp', 'id_club', idClub),
        watchData: (club) =>
            _watchTeamComps([...club.defaultTeamComps, ...club.teamComps]),
      );

  /// The club with this line-up selected
  Future<Club> fetchTeamComp(int idTeamComp, Profile user) async {
    final row = await _client
        .from('games_teamcomp')
        .select('*, clubs!games_teamcomp_id_club_fkey(*), game_orders(*)')
        .eq('id', idTeamComp)
        .maybeSingle();
    // The server hides the line-up of the others until the game starts
    if (row == null) {
      throw 'Only the team manager can see the teamcomp before the game is played';
    }
    return Club.fromMap(row['clubs'], user)
      ..selectedTeamComp = (await _withPlayers([row], user)).single;
  }

  Stream<Club> streamTeamComp(int idTeamComp, Profile user) => liveQuery(
        fetch: () => fetchTeamComp(idTeamComp, user),
        watch: watchEqual(_client, 'games_teamcomp', 'id', idTeamComp),
        watchData: _watchSelected,
      );

  /// The club with its line-up of this week selected, if there is one
  Future<Club> fetchTeamCompOfWeek(
      int idClub, int season, int week, Profile user) async {
    final row = await _client
        .from('clubs')
        .select(_withLineUps)
        .eq('id', idClub)
        .eq('games_teamcomp.season_number', season)
        .eq('games_teamcomp.week_number', week)
        .single();
    final teamComps = await _withPlayers(row['games_teamcomp'], user);
    return Club.fromMap(row, user)..selectedTeamComp = teamComps.lastOrNull;
  }

  Stream<Club> streamTeamCompOfWeek(
          int idClub, int season, int week, Profile user) =>
      liveQuery(
        fetch: () => fetchTeamCompOfWeek(idClub, season, week, user),
        watch: watchEqual(_client, 'games_teamcomp', 'id_club', idClub),
        watchData: _watchSelected,
      );

  /// The players are asked by id, as they can have changed club since the game
  Future<List<TeamComp>> _withPlayers(List<dynamic> rows, Profile user) async {
    final teamComps = [
      for (final row in rows)
        TeamComp.fromMap(row)
          ..subs = ([
            for (final order in row['game_orders']) GameSub.fromMap(order)
          ]..sort((a, b) => (a.minute ?? 999).compareTo(b.minute ?? 999)))
    ];
    final players = await PlayerService(client: _client)
        .fetchByIds(_idPlayers(teamComps).toList(), user);
    for (final teamComp in teamComps) {
      teamComp.initPlayers(players);
    }
    return teamComps;
  }

  Set<int> _idPlayers(List<TeamComp> teamComps) => {
        for (final teamComp in teamComps)
          ...teamComp.playersIdToListOfInt().whereType<int>()
      };

  DataWatch _watchSelected(Club club) => _watchTeamComps(
      [if (club.selectedTeamComp != null) club.selectedTeamComp!]);

  /// The orders and the players (their notes and numbers are shown)
  DataWatch _watchTeamComps(List<TeamComp> teamComps) => watchAll([
        watchIds(_client, 'game_orders', 'id_teamcomp',
            teamComps.map((teamComp) => teamComp.id)),
        // For a deleted order the server only gives its id, not its line-up
        watchIds(_client, 'game_orders', 'id', [
          for (final teamComp in teamComps)
            for (final order in teamComp.subs) order.id
        ]),
        watchIds(_client, 'players', 'id', _idPlayers(teamComps)),
      ]);
}
