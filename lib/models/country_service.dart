import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/country.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The countries: they almost never change, so they are not live
class CountryService {
  CountryService({SupabaseClient? client}) : _client = client ?? supabase;

  final SupabaseClient _client;
  Future<Map<int, Country>>? _byId;

  /// All the countries, or only the ones of a [continent]
  Future<List<Country>> fetchCountries({String? continent}) async {
    var request = _client.from('countries').select();
    if (continent != null) request = request.eq('continent', continent);
    final rows = await request.order('id', ascending: true);
    return rows.map(Country.fromMap).toList();
  }

  /// One country, for the flags and names: all are loaded once, then kept
  Future<Country> fetchCountry(int idCountry) async {
    final loading = _byId ??= fetchCountries().then(
        (countries) => {for (final country in countries) country.id: country});
    try {
      return (await loading)[idCountry]!;
    } catch (_) {
      if (identical(_byId, loading)) _byId = null; // To try again next time
      rethrow;
    }
  }

  /// One country with its clubs and its players, the best ones first
  Future<Country> fetchCountryPage(int idCountry, Profile user) async {
    final row = await _client
        .from('countries')
        .select('*, clubs(*), players(*)')
        .eq('id', idCountry)
        .order('elo_points', referencedTable: 'clubs')
        .order('performance_score_real', referencedTable: 'players')
        .single();
    return Country.fromMap(row)
      ..clubsAll = [for (final club in row['clubs']) Club.fromMap(club, user)]
      ..playersAll = [
        for (final player in row['players']) Player.fromMap(player, user)
      ];
  }
}

final countryService = CountryService();
