import 'package:flutter/foundation.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/player/class/player.dart';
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
  static int _numberChannels = 0;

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
  VoidCallback watchPlayers(List<int> idPlayers, VoidCallback onChange) {
    bool wasConnected = false;
    final channel = _client
        .channel('players_page_${_numberChannels++}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'players',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.inFilter,
            column: 'id',
            value: idPlayers,
          ),
          callback: (_) => onChange(),
        )
        .subscribe((status, [error]) {
      if (status != RealtimeSubscribeStatus.subscribed) return;
      if (wasConnected) onChange(); // Changes were missed while disconnected
      wasConnected = true;
    });
    return () => _client.removeChannel(channel);
  }
}
