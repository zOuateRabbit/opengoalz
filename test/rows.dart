import 'package:opengoalz/models/profile.dart';

/// Rows of the server, for the tests
Map<String, dynamic> profileRow(
        {String username = 'ann', int? defaultClub = 1}) =>
    {
      'uuid_user': 'id-ann',
      'username': username,
      'created_at': '2026-01-01T00:00:00Z',
      'id_default_club': defaultClub,
      'last_username_update': null,
      'credits_available': 0,
      'date_delete': null,
      'date_last_credits_claim': null,
    };

Map<String, dynamic> clubRow(int id, {int cash = 0}) => {
      for (final column in [
        'number_fans', 'pos_league', 'training_weight', //
        'expenses_training_applied', 'expenses_players', 'expenses_staff',
        'expenses_total', 'revenues_sponsors', 'revenues_total',
        'expenses_tax', 'league_points', 'league_goals_for',
        'league_goals_against', 'scouts_weight', 'expenses_scouts_applied',
        'expenses_transfers_done', 'revenues_transfers_done', 'elo_points',
        'expenses_players_ratio_target', 'expenses_players_ratio',
        'expenses_training_target', 'expenses_scouts_target',
        'revenues_sponsors_last_season', 'revenues_transfers_expected',
        'expenses_transfers_expected', 'number_players', 'id_league',
        'id_multiverse', 'id_country'
      ])
        column: 0,
      'id': id,
      'created_at': '2026-01-01T00:00:00Z',
      'username': 'ann',
      'name': 'Club $id',
      'cash': cash,
      'lis_last_results': <int>[],
      'id_games': <int>[],
      'can_update_name': false,
      'continent': 'Europe',
    };

final annProfile = Profile.fromMap(profileRow(defaultClub: null));
