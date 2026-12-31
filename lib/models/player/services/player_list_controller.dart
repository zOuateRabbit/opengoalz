import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:opengoalz/models/player/class/player.dart';

/// Some players of a search, and how many it finds in total
typedef PlayersFound = ({List<Player> players, int total});

/// The players of a search, loaded [pageSize] at a time.
///
/// Up to [maxLive] results, the list follows the changes of the server.
/// Above, it is refreshed by hand with [reload]: the server refuses to watch
/// more than 100 rows.
class PlayerListController extends ChangeNotifier {
  PlayerListController({required this.fetch, required this.watch});

  static const pageSize = 50;
  static const maxLive = 100;

  /// All the changes of this time are loaded together
  static const liveDelay = Duration(seconds: 3);

  final Future<PlayersFound> Function(int offset, int limit) fetch;

  /// Calls onChange when one of the players changes, until the function it
  /// returns is called
  final VoidCallback Function(List<int> idPlayers, VoidCallback onChange) watch;

  List<Player> players = [];
  int total = 0;
  Object? error;

  /// False until the first answer of the server
  bool isLoaded = false;

  bool get hasMore => players.length < total;

  /// Each reload has its number: the late answers of the ones before are ignored
  int _reload = 0;
  bool _isLoadingMore = false;
  bool _isDisposed = false;
  Timer? _liveTimer;
  VoidCallback? _stopWatching;
  List<int> _watchedIds = [];

  /// Loads the players again, as many as there are now. [fromStart] forgets them
  /// first, for another search or sort
  Future<void> reload({bool fromStart = false}) async {
    final number = ++_reload;
    _isLoadingMore = false;
    if (fromStart) {
      players = [];
      total = 0;
      isLoaded = false;
      error = null;
      notifyListeners();
    }
    await _load(
        number, 0, players.length > pageSize ? players.length : pageSize,
        (found) {
      players = found;
    });
  }

  /// Loads the next players
  Future<void> loadMore() async {
    if (_isLoadingMore || !hasMore || error != null) return;
    _isLoadingMore = true;
    await _load(_reload, players.length, pageSize, (found) {
      // The list may have moved on the server since the last page
      final ids = {for (final player in players) player.id};
      players = [
        ...players,
        ...found.where((player) => !ids.contains(player.id)),
      ];
    });
  }

  Future<void> _load(int number, int offset, int limit,
      void Function(List<Player> found) store) async {
    try {
      final found = await fetch(offset, limit);
      if (_isDisposed || number != _reload) return;
      final previous = players.length;
      store(found.players);
      // Nothing new: the end of the list, whatever the total says
      total = offset > 0 && players.length == previous
          ? players.length
          : found.total;
      error = null;
    } catch (e) {
      if (_isDisposed || number != _reload) return;
      debugPrint('Could not load the players: $e');
      error = e;
    }
    isLoaded = true;
    _isLoadingMore = false;
    _updateWatch();
    notifyListeners();
  }

  void _updateWatch() {
    final ids = total > maxLive
        ? <int>[]
        : ([for (final player in players) player.id]..sort());
    if (listEquals(ids, _watchedIds)) return;
    _stopWatching?.call();
    _watchedIds = ids;
    _stopWatching = ids.isEmpty ? null : watch(ids, _onChange);
  }

  void _onChange() {
    if (_isDisposed || (_liveTimer?.isActive ?? false)) return;
    _liveTimer = Timer(liveDelay, reload);
  }

  @override
  void dispose() {
    _isDisposed = true;
    _liveTimer?.cancel();
    _stopWatching?.call();
    super.dispose();
  }
}
