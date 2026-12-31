import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/live_query.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/league/league.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The clubs on the server
class ClubService {
  ClubService({SupabaseClient? client}) : _client = client ?? supabase;

  final SupabaseClient _client;

  /// The club, its league and its number of players, in one request
  Future<Club> fetchClub(int idClub, Profile user) async {
    // Which link to follow: the coach, the scout and the league of the next
    // season are links to the same tables
    final map = await _client
        .from('clubs')
        .select('*, league:leagues!clubs_id_league_fkey(*), '
            'players!players_id_club_fkey(count)')
        .isFilter('players.date_retire', null)
        .eq('id', idClub)
        .single();
    return Club.fromMap(
        {...map, 'number_players': map['players'][0]['count']}, user)
      ..league = League.fromMap(map['league']);
  }

  /// The club, again each time it changes
  Stream<Club> streamClub(int idClub, Profile user) => liveQuery(
        fetch: () => fetchClub(idClub, user),
        watch: watchEqual(_client, 'clubs', 'id', idClub),
      );

  /// The club with its coach and its scout
  Future<Club> fetchStaff(int idClub, Profile user) async {
    final row = await _client
        .from('clubs')
        .select('*, coach:players!clubs_id_coach_fkey(*), '
            'scout:players!clubs_id_scout_fkey(*)')
        .eq('id', idClub)
        .single();
    Player? player(String role) =>
        row[role] == null ? null : Player.fromMap(row[role], user);
    return Club.fromMap(row, user)
      ..coach = player('coach')
      ..scout = player('scout');
  }

  Stream<Club> streamStaff(int idClub, Profile user) => liveQuery(
        fetch: () => fetchStaff(idClub, user),
        watch: watchEqual(_client, 'clubs', 'id', idClub),
      );
}
