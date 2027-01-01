import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'rows.dart';

/// A server with a few rows in each table, to open any page of the app.
///
/// It does not filter: a table always gives the same rows, with all that the
/// pages ask with them.
Future<void> startSampleServer() async {
  SharedPreferences.setMockInitialValues({});
  await Supabase.initialize(
    url: 'https://server.test',
    anonKey: 'key',
    httpClient: MockClient((request) async {
      final table = request.url.pathSegments.last;
      var rows = sampleRows(table, request.url.queryParameters);
      final id = request.url.queryParameters['id'];
      if (id != null && id.startsWith('eq.')) {
        final row = rows.where((row) => 'eq.${row['id']}' == id);
        if (row.isNotEmpty) rows = row.toList();
      }
      final isSingle =
          request.headers['Accept']?.contains('pgrst.object') ?? false;
      return http.Response(
        jsonEncode(isSingle ? rows.first : rows),
        200,
        headers: {
          'content-type': 'application/json; charset=utf-8',
          'content-range': '0-${rows.length}/${rows.length}',
        },
        request: request,
      );
    }),
    authOptions: const FlutterAuthClientOptions(
      localStorage: EmptyLocalStorage(),
      detectSessionInUri: false,
      autoRefreshToken: false,
    ),
  );
  await supabase.auth.recoverSession(jsonEncode(_session));
}

/// The user ann, with two clubs
Future<UserSessionProvider> sampleUser(BuildContext context) async {
  final provider = UserSessionProvider(
    watch: (table, column, value, {orderBy, ascending = false}) =>
        Stream.value(table == 'clubs'
            ? [sampleClub(1), sampleClub(2)]
            : table == 'players'
                ? [_embodied]
                : sampleRows(table, const {})),
    connectedUserId: () => 'id-ann',
  );
  await provider.providerFetchUser(context, userId: 'id-ann');
  await Future<void>.delayed(const Duration(milliseconds: 10));
  return provider;
}

const _clubs = [
  'Olympique de Saint-Étienne',
  'FC Kart',
  'Racing Club de Strasbourg',
  'Real Sociedad',
  'Borussia Mönchengladbach',
  'Ajax',
];
const _names = [
  ('Jean', 'Dupont'),
  ('Maximiliano', 'Fernandez-Rodriguez'),
  ('Li', 'Wu'),
  ('Kylian', 'Moreau'),
  ('Oluwaseun', 'Adebayo'),
  ('Tom', 'Smith'),
];

String _day(int days) =>
    DateTime.now().toUtc().add(Duration(days: days)).toIso8601String();

Map<String, dynamic> sampleClub(int id) => {
      ...clubRow(id, cash: 1250000),
      'name': _clubs[(id - 1) % _clubs.length],
      'username': id <= 2 ? 'ann' : null,
      'user_since': id <= 2 ? '2026-01-01T00:00:00Z' : null,
      'number_fans': 1200 * id,
      'pos_league': (id - 1) % 6 + 1,
      'league_points': 18 - 2 * id,
      'league_goals_for': 21,
      'league_goals_against': 12 + id,
      'elo_points': 1500 + 10 * id,
      'revenues_sponsors': 50000,
      'revenues_total': 60000,
      'revenues_transfers_done': 10000,
      'expenses_players': 21000,
      'expenses_staff': 3000,
      'expenses_total': 45000,
      'expenses_tax': 6000,
      'expenses_training_target': 5000,
      'expenses_training_applied': 5000,
      'expenses_scouts_target': 2000,
      'expenses_scouts_applied': 2000,
      'expenses_players_ratio_target': 0.75,
      'expenses_players_ratio': 0.75,
      'training_weight': 4000,
      'scouts_weight': 8200,
      'number_players': 23,
      'season_number': 2,
      'id_league': 3,
      'id_multiverse': 1,
      'id_country': 1,
      'lis_last_results': [3, 1, 0, 3, 3],
      'id_games': [1, 2, 3],
    };

Map<String, dynamic> samplePlayer(int id) {
  final (first, last) = _names[(id - 1) % _names.length];
  return {
    ...playerRow(id),
    'first_name': first,
    'last_name': last,
    'id_club': (id - 1) % 6 + 1,
    'id_country': 1,
    'shirt_number': id,
    'date_birth': _day(-(2200 + 90 * id)),
    'expenses_expected': 1200,
    'expenses_payed': 1100,
    'expenses_target': 1200,
    'expenses_missed': 300,
    for (final (i, stat) in [
      'keeper', 'defense', 'passes', 'playmaking', 'winger', 'scoring', //
      'freekick', 'motivation', 'form', 'stamina', 'energy', 'experience',
      'loyalty', 'leadership', 'discipline', 'communication', 'aggressivity',
      'composure', 'teamwork'
    ].indexed)
      stat: 20 + (i * 17 + id * 7) % 70,
    'performance_score_real': 45.5,
    'performance_score_theoretical': 60.2,
    'training_coef': [1, 2, 3, 2, 1, 4, 1],
    'date_end_contract': _day(60),
    'size': 182,
    'coef_coach': 40,
    'coef_scout': 55,
    'notes_small': 'CB',
    'user_points_available': 3.5,
    if (id == 2) ...{
      'date_bid_end': _day(2),
      'transfer_price': 15000,
    },
    if (id == 3) 'date_end_injury': _day(9),
    'club': sampleClub((id - 1) % 6 + 1),
    'multiverses': _world,
    'transfers_bids': [
      if (id == 2) ...[
        for (final bid in [1, 2])
          {
            'id': bid,
            'created_at': _day(-bid),
            'amount': 15000 + 1000 * bid,
            'id_club': 3,
            'id_player': id,
            'name_club': _clubs[2],
            'club': sampleClub(3),
          },
      ],
    ],
    'transfers_embodied_players_offers': [
      for (final offer in [1, 2])
        {
          'id': offer,
          'created_at': _day(-offer),
          'id_player': id,
          'id_club': offer,
          'expenses_offered': 1400 * offer,
          'date_limit': _day(5),
          'number_season': 2,
          'comment_for_player': 'We need a striker like you',
          'comment_for_club': '',
        },
    ],
  };
}

final _embodied = {
  ...samplePlayer(4),
  'username': 'ann',
  'user_notes': 'My star'
};

final _world = {
  'id': 1,
  'name': 'Earth',
  'speed': 1,
  'season_number': 2,
  'date_season_start': _day(-30),
  'date_handling': _day(1),
  'date_season_end': _day(68),
  'week_number': 4,
  'day_number': 3,
  'cash_printed': 12000,
  'last_run': _day(0),
};

Map<String, dynamic> _game(int id, int left, int right, int week) {
  final isPlayed = week < 4;
  return {
    ...gameRow(id, left, right, isPlaying: isPlayed ? false : null),
    'week_number': week,
    'date_start': _day(7 * (week - 4)),
    'date_end': isPlayed ? _day(7 * (week - 4)) : null,
    'is_league': true,
    'id_league': 3,
    'score_left': isPlayed ? 2 : null,
    'score_right': isPlayed ? 1 : null,
    'expected_elo_result': [0.25, 0.25, 0.5],
    'elo_left': 1500,
    'elo_right': 1520,
    'games_description': {'description': 'League game of week $week'},
    'left': sampleClub(left),
    'right': sampleClub(right),
    'games_teamcomp': [_teamComp(1, left), _teamComp(2, right)],
    'game_events': [
      if (isPlayed)
        for (final (i, minute) in [12, 48, 80].indexed)
          {
            ...eventRow(10 * id + i, id, idPlayer: i + 1),
            'id_player2': i + 2,
            'id_club': i == 1 ? right : left,
            'game_minute': minute,
            'game_events_type': {
              'description': 'Great shot by {player1} from a pass of {player2}'
            },
          }
    ],
    'game_player_stats_best': [
      for (var player = 1; player <= 6; player++)
        statsRow(player, id, player, player)
    ],
  };
}

const _positions = [
  'idgoalkeeper', 'idleftbackwinger', 'idleftcentralback', 'idcentralback', //
  'idrightcentralback', 'idrightbackwinger'
];

Map<String, dynamic> _teamComp(int id, int club, {int season = 2}) => {
      ...teamCompRow(id, club, season: season, week: id),
      'is_played': true,
      for (final (i, position) in _positions.indexed) position: i + 1,
      'game_orders': [
        {
          'id': id,
          'created_at': _day(-1),
          'id_teamcomp': id,
          'id_player_out': 2,
          'id_player_in': 3,
          'minute': 60,
          'condition': -1,
        }
      ],
    };

final _games = [
  _game(1, 1, 2, 1),
  _game(2, 3, 1, 2),
  _game(3, 1, 4, 5),
  _game(4, 5, 6, 1),
  _game(5, 3, 4, 1),
];

List<Map<String, dynamic>> sampleRows(
        String table, Map<String, String> parameters) =>
    switch (table) {
      'profiles' => [
          {
            ...profileRow(username: 'ann'),
            'credits_available': 650,
            'clubs': [sampleClub(1)],
            'players': [_embodied],
          }
        ],
      'clubs' => [
          for (var id = 1; id <= 6; id++)
            {
              ...sampleClub(id),
              'league': leagueRow(3),
              'multiverses': _world,
              'players': [
                {'count': 23}
              ],
              'coach': samplePlayer(5),
              'scout': null,
              'games_teamcomp': [
                _teamComp(1, id, season: 0),
                _teamComp(2, id, season: 0),
                _teamComp(3, id),
                _teamComp(4, id),
              ],
            }
        ],
      'players' => [
          for (var id = 1; id <= 6; id++)
            {
              ...samplePlayer(id),
              'game_player_stats_best': [
                for (var game = 1; game <= 3; game++)
                  {
                    ...statsRow(game, game, id, game + 3),
                    'games': _games[game - 1]
                  }
              ],
            }
        ],
      'games' => _games,
      'games_teamcomp' => [
          {..._teamComp(3, 1), 'clubs': sampleClub(1)}
        ],
      'leagues' => [
          {...leagueRow(3), 'games': _games}
        ],
      'multiverses' => [
          _world,
          {..._world, 'id': 2, 'name': 'Mars', 'speed': 7}
        ],
      'countries' => [
          for (final (i, (name, iso, continent)) in [
            ('France', 'FR', 'Europe'),
            ('Brazil', 'BR', 'South America'),
            ('Japan', 'JP', 'Asia'),
            ('Bosnia and Herzegovina', 'BA', 'Europe'),
          ].indexed)
            {
              'id': i + 1,
              'name': name,
              'iso2': iso,
              'continents': [continent],
              'is_active': true,
              'clubs': [for (var id = 1; id <= 6; id++) sampleClub(id)],
              'players': [for (var id = 1; id <= 6; id++) samplePlayer(id)],
            }
        ],
      'mails' => [
          for (var id = 1; id <= 4; id++)
            {
              'id': id,
              'created_at': _day(-id),
              'id_club_to': id.isEven ? 1 : null,
              'username_to': id.isEven ? null : 'ann',
              'title': 'Week $id: your player asks for a better contract',
              'message': 'The player wants to talk about their contract.',
              'username_from': null,
              'sender_role': 'Secretary',
              'is_read': id > 2,
              'is_favorite': id == 1,
              'is_game_result': id == 3,
              'is_transfer_info': id == 2,
              'is_season_info': false,
              'is_club_info': id == 4,
            }
        ],
      'players_favorite' => [
          {
            'id': 1,
            'created_at': _day(-3),
            'id_club': 1,
            'id_player': 5,
            'promised_expenses': 1500,
            'notes': 'Good keeper',
          }
        ],
      'players_poaching' => [
          {
            'id': 1,
            'created_at': _day(-3),
            'id_club': 1,
            'id_player': 6,
            'notes': 'For the attack',
            'investment_target': 500,
            'investment_weekly': [500, 400, 500],
            'affinity': 12.5,
            'lis_affinity': [2.0, 8.0, 12.5],
            'max_price': 20000,
            'to_delete': false,
          }
        ],
      'messages' => [
          for (var id = 1; id <= 6; id++)
            {
              'id': 'message-$id',
              'profile_id': id.isEven ? 'id-ann' : 'id-bob',
              'content': id == 3
                  ? 'A long message to see how the text wraps in the chat when '
                      'it does not fit on one line of the screen'
                  : 'Hello $id',
              'created_at': _day(-id),
            }
        ],
      'clubs_history_weekly' => [
          for (var week = 1; week <= 14; week++)
            {
              ...sampleClub(1),
              'id': week,
              'id_club': 1,
              'week_number': week,
              'season_number': 1,
              'cash': 900000 + 40000 * week,
              'number_fans': 1000 + 30 * week,
            }
        ],
      'players_history_stats' => [
          for (var week = 1; week <= 8; week++)
            {...samplePlayer(1), 'id': week, 'created_at': _day(7 * week - 60)}
        ],
      'clubs_history' || 'players_history' || 'profile_events' => [
          for (var id = 1; id <= 4; id++)
            {
              'id': id,
              'created_at': _day(-30 * id),
              'description': 'Something important happened, number $id',
              'is_transfer_description': false,
              'is_ranking_description': id.isEven,
            }
        ],
      _ => [],
    };

/// The fonts of the app: without them each letter is a square, too wide
Future<void> loadAppFonts(
    String flutterRoot, Future<ByteData> Function(String) read) async {
  final folder = '$flutterRoot/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final style in ['Regular', 'Medium', 'Bold', 'Italic', 'BoldItalic']) {
    roboto.addFont(read('$folder/Roboto-$style.ttf'));
  }
  await roboto.load();
  await (FontLoader('MaterialIcons')
        ..addFont(read('$folder/MaterialIcons-Regular.otf')))
      .load();
}

String _base64(Object value) =>
    base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');

/// The user is logged in, with a token that nobody checks
final _session = {
  'access_token': '${_base64({'alg': 'HS256', 'typ': 'JWT'})}.${_base64({
        'sub': 'id-ann',
        'exp': 4102444800
      })}.sign',
  'expires_in': 3600,
  'refresh_token': 'refresh',
  'token_type': 'bearer',
  'user': {
    'id': 'id-ann',
    'aud': 'authenticated',
    'created_at': '2026-01-01T00:00:00Z',
    'app_metadata': <String, Object>{},
    'user_metadata': <String, Object>{},
  },
};
