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

Map<String, dynamic> playerRow(int id, {double keeper = 0, String? surname}) =>
    {
      for (final column in [
        'expenses_expected', 'expenses_payed', 'expenses_missed', //
        'expenses_missed_to_pay_in_priority', 'expenses_target',
        'training_points_used', 'defense', 'playmaking', 'passes', 'scoring',
        'freekick', 'winger', 'form', 'motivation', 'stamina', 'energy',
        'experience', 'performance_score_real', 'performance_score_theoretical',
        'loyalty', 'leadership', 'discipline', 'communication', 'aggressivity',
        'composure', 'teamwork', 'size', 'coef_coach', 'coef_scout',
        'user_points_available', 'user_points_used',
      ])
        column: 0,
      'id': id,
      'keeper': keeper,
      'surname': surname,
      'created_at': '2026-01-01T00:00:00Z',
      'date_birth': '2026-01-01T00:00:00Z',
      'date_arrival': '2026-01-01T00:00:00Z',
      'first_name': 'Ann',
      'last_name': 'Player$id',
      'id_multiverse': 1,
      'multiverse_speed': 1,
      'training_coef': [],
      'id_games_played': [],
      'notes': '',
      'notes_small': '',
      'is_staff': false,
    };

Map<String, dynamic> leagueRow(int id) => {
      'id': id,
      'id_multiverse': 1,
      'season_number': 2,
      'continent': 'Europe',
      'level': 1,
      'number': 1,
      'is_finished': false,
      'name': 'League $id',
    };

/// A game with what is asked with it, see GameService.joined
Map<String, dynamic> gameRow(int id, int? left, int? right,
        {int week = 1, bool? isPlaying}) =>
    {
      'id': id,
      'id_club_left': left,
      'id_club_right': right,
      'is_playing': isPlaying,
      'date_start': '2026-01-0${week}T00:00:00Z',
      'week_number': week,
      'season_number': 2,
      'id_multiverse': 1,
      'id_games_description': 1,
      'is_left_forfeit': false,
      'is_right_forfeit': false,
      'games_description': {'description': 'Week $week'},
      'left': left == null ? null : clubRow(left),
      'right': right == null ? null : clubRow(right),
    };

Map<String, dynamic> eventRow(int id, int idGame, {int? idPlayer}) => {
      'id': id,
      'created_at': '2026-01-01T00:00:00Z',
      'id_game': idGame,
      'event_type': 'GOAL',
      'id_event_type': 1,
      'id_player': idPlayer,
      'id_club': 1,
      'game_minute': 10,
      'game_period': 1,
      'game_events_type': {'description': 'A goal'},
    };

Map<String, dynamic> statsRow(int id, int idGame, int idPlayer, int stars) => {
      'id': id,
      'created_at': '2026-01-01T00:00:00Z',
      'id_game': idGame,
      'id_player': idPlayer,
      'weights': [1, 1, 1, 1, 1, 1, 1],
      'position': 1,
      'sum_weights': 7,
      'stars': stars,
      'is_left_club_player': true,
    };

Map<String, dynamic> teamCompRow(int id, int idClub,
        {int season = 2, int week = 1, int? goalKeeper}) =>
    {
      'id': id,
      'created_at': '2026-01-01T00:00:00Z',
      'id_club': idClub,
      'season_number': season,
      'week_number': week,
      'name': 'Line-up $id',
      'description': '',
      'is_played': false,
      'idgoalkeeper': goalKeeper,
    };
