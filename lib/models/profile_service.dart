import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/live_query.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The other users, the connected one is in the [UserSessionProvider]
class ProfileService {
  ProfileService({SupabaseClient? client}) : _client = client ?? supabase;

  final SupabaseClient _client;

  /// The user whose [column] is [value] with their clubs and players, null if
  /// there is none
  Future<Profile?> fetchProfile(
      String column, String value, Profile connectedUser) async {
    final row = await _client
        .from('profiles')
        .select('*, clubs!clubs_username_fkey(*), '
            'players!players_username_fkey(*)')
        .eq(column, value)
        .order('user_since', referencedTable: 'clubs')
        .maybeSingle();
    if (row == null) return null;
    final user = Profile.fromMap(row);
    return user
      ..clubs = [
        for (final club in row['clubs']) Club.fromMap(club, connectedUser)
      ]
      ..playersIncarnated = [
        for (final player in row['players']) Player.fromMap(player, user)
      ];
  }

  Stream<Profile?> streamProfile(
          String column, String value, Profile connectedUser) =>
      liveQuery(
        fetch: () => fetchProfile(column, value, connectedUser),
        watch: watchEqual(_client, 'profiles', column, value),
      );
}
