import 'package:flutter/foundation.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/live_query.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/multiverse/multiverse.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/embodied/transfers_embodied_players_offer.dart';
import 'package:opengoalz/models/player/player_sort.dart';
import 'package:opengoalz/models/player/services/player_list_controller.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/models/transfer_bid.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The players on the server
class PlayerService {
  PlayerService({SupabaseClient? client}) : _client = client ?? supabase;

  final SupabaseClient _client;

  /// [limit] players of the search from the [offset]th, with their bids: one
  /// request, whatever the number of players
  Future<PlayersFound> fetchPlayers(
      PlayerSearchCriterias criterias, Profile user,
      {PlayerSort? sort, required int offset, required int limit}) async {
    // Without a choice: the first sales to end, or the youngest players
    sort ??= criterias.onTransferList
        ? const PlayerSort(PlayerSortField.sellDate, isAscending: true)
        : const PlayerSort(PlayerSortField.age, isAscending: true);
    final response = await criterias
        .applyTo(_client.from('players').select('*, transfers_bids(*)'))
        .order(sort.field.column, ascending: sort.isColumnAscending)
        .order('id', ascending: true) // Always the same order between equals
        .order('created_at', ascending: true, referencedTable: 'transfers_bids')
        .range(offset, offset + limit - 1)
        .count(CountOption.exact);
    return (
      players: [
        for (final map in response.data)
          Player.fromMap(map, user)
            ..transferBids = [
              for (final bid in map['transfers_bids']) TransferBid.fromMap(bid)
            ],
      ],
      total: response.count,
    );
  }

  Future<int> countPlayers(PlayerSearchCriterias criterias) =>
      criterias.applyTo(_client.from('players').count(CountOption.exact));

  /// Calls [onChange] when one of the players changes: a new bid changes the
  /// player too. The function returned stops it
  VoidCallback watchPlayers(List<int> idPlayers, VoidCallback onChange) =>
      watchIds(_client, 'players', 'id', idPlayers).watch(onChange);

  /// The player with their club, their world and the bids on them
  Future<Player> fetchPlayer(int idPlayer, Profile user) async {
    final row = await _client
        .from('players')
        .select('*, club:clubs!players_id_club_fkey(*), multiverses(*), '
            'transfers_bids(*, club:clubs(*))')
        .eq('id', idPlayer)
        .order('created_at', ascending: true, referencedTable: 'transfers_bids')
        .single();
    return _withClubAndBids(row, user)
      ..multiverse = Multiverse.fromMap(row['multiverses']);
  }

  /// The player, again each time they change or receive a bid
  Stream<Player> streamPlayer(int idPlayer, Profile user) => liveQuery(
        fetch: () => fetchPlayer(idPlayer, user),
        watch: watchEqual(_client, 'players', 'id', idPlayer),
      );

  /// The player with the offers of the clubs, the oldest first
  Future<Player> fetchPlayerWithOffers(int idPlayer, Profile user) async {
    final row = await _client
        .from('players')
        .select('*, transfers_embodied_players_offers(*)')
        .eq('id', idPlayer)
        .order('created_at',
            ascending: true,
            referencedTable: 'transfers_embodied_players_offers')
        .single();
    return Player.fromMap(row, user)
      ..offersForEmbodied = [
        for (final offer in row['transfers_embodied_players_offers'])
          TransfersEmbodiedPlayersOffer.fromMap(offer)
      ];
  }

  Stream<Player> streamPlayerWithOffers(int idPlayer, Profile user) =>
      liveQuery(
        fetch: () => fetchPlayerWithOffers(idPlayer, user),
        watch: watchEqual(_client, 'transfers_embodied_players_offers',
            'id_player', idPlayer),
      );

  /// These players, the oldest first
  Future<List<Player>> fetchByIds(List<int> idPlayers, Profile user) async {
    if (idPlayers.isEmpty) return [];
    final rows = await _client
        .from('players')
        .select()
        .inFilter('id', idPlayers)
        .order('date_birth', ascending: true);
    return [for (final row in rows) Player.fromMap(row, user)];
  }

  Stream<List<Player>> streamByIds(List<int> idPlayers, Profile user) =>
      liveQuery(
        fetch: () => fetchByIds(idPlayers, user),
        watch: watchIds(_client, 'players', 'id', idPlayers).watch,
      );

  /// The players the club made a bid on, then the other ones it is selling
  Future<List<Player>> fetchTransfers(int idClub, Profile user) async {
    const joined = '*, club:clubs!players_id_club_fkey(*), transfers_bids(*)';
    final [bids, sales] = await Future.wait([
      _client
          .from('players')
          .select('$joined, own_bids:transfers_bids!inner(id)')
          .eq('own_bids.id_club', idClub)
          .order('date_birth', ascending: true)
          .order('created_at',
              ascending: true, referencedTable: 'transfers_bids'),
      _client
          .from('players')
          .select(joined)
          .eq('id_club', idClub)
          .not('date_bid_end', 'is', null)
          .order('date_birth', ascending: true)
          .order('created_at',
              ascending: true, referencedTable: 'transfers_bids'),
    ]);
    final idsBids = {for (final row in bids) row['id']};
    return [
      for (final row in [
        ...bids,
        ...sales.where((row) => !idsBids.contains(row['id']))
      ])
        _withClubAndBids(row, user)
    ];
  }

  Stream<List<Player>> streamTransfers(int idClub, Profile user) => liveQuery(
        fetch: () => fetchTransfers(idClub, user),
        // Its players and its bids, then the bids of the others
        watch: (onChange) => watchAll([
          watchIds(_client, 'players', 'id_club', [idClub]),
          watchIds(_client, 'transfers_bids', 'id_club', [idClub]),
        ]).watch(onChange),
        watchData: (players) => watchIds(
            _client, 'players', 'id', players.map((player) => player.id)),
      );

  Player _withClubAndBids(Map<String, dynamic> row, Profile user) =>
      Player.fromMap(row, user)
        ..club = row['club'] == null ? null : Club.fromMap(row['club'], user)
        ..transferBids = [
          for (final bid in row['transfers_bids'])
            TransferBid.fromMap(bid)
              ..club =
                  bid['club'] == null ? null : Club.fromMap(bid['club'], user)
        ];
}
