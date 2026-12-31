import 'dart:async';
import 'package:flutter/material.dart';
import 'package:collection/collection.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/dialogs/playerSearchDialogBox.dart';
import 'package:opengoalz/models/player/widgets/cards/player_card.dart';
import 'package:opengoalz/models/player/widgets/player_embodied_offers_button.dart';
import 'package:opengoalz/models/player/widgets/player_user_points_button.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';
import 'package:opengoalz/widgets/live_builder.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:opengoalz/widgets/player_sort_button.dart';
import 'package:provider/provider.dart';
import 'package:opengoalz/widgets/appDrawer.dart';
import 'package:opengoalz/widgets/error_with_back_button.dart';
import 'package:opengoalz/models/player/services/player_service.dart';
import 'package:opengoalz/models/player/widgets/player_name_tooltip.dart';

class PlayersPage extends StatefulWidget {
  final PlayerSearchCriterias playerSearchCriterias;
  final bool isReturningPlayer;

  const PlayersPage(
      {super.key,
      required this.playerSearchCriterias,
      this.isReturningPlayer = false});

  @override
  State<PlayersPage> createState() => _PlayersPageState();
}

class _PlayersPageState extends State<PlayersPage> {
  final PlayerService _playerService = PlayerService();
  late Future<List<int>> _playerIdsFuture;
  late PlayerSearchCriterias _currentSearchCriterias;
  bool _hideRemovedPlayers = true;
  Timer? _refreshTimer;
  bool _hasUpdates = false;
  List<int> _currentPlayerIds = [];

  @override
  void initState() {
    super.initState();
    _currentSearchCriterias = widget.playerSearchCriterias;
    _initializeFuture();
    _startRefreshTimer();
  }

  void _initializeFuture() {
    if (!mounted) return;
    setState(() {
      _hasUpdates = false;
      _playerIdsFuture = _currentSearchCriterias.fetchPlayerIds();
      _playerIdsFuture.then((ids) => _currentPlayerIds = ids,
          onError: (_) {}); // Shown by the FutureBuilder
    });
  }

  void _startRefreshTimer() {
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (timer) async {
      try {
        final newPlayerIds = await _currentSearchCriterias.fetchPlayerIds();
        if (!mounted) return;

        // Early return if lengths differ (most common case)
        if (_currentPlayerIds.length != newPlayerIds.length) {
          setState(() {
            _hasUpdates = true;
          });
          return;
        }

        // Use ListEquality for more efficient comparison
        if (!const ListEquality().equals(_currentPlayerIds, newPlayerIds)) {
          setState(() {
            _hasUpdates = true;
          });
        }
      } catch (error) {
        debugPrint('PlayersPage: Error checking for updates: $error');
        // Optionally handle the error (e.g., show a message to the user)
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Profile user =
        Provider.of<UserSessionProvider>(context, listen: false).user;
    return FutureBuilder<List<int>>(
      future: _playerIdsFuture,
      builder: (context, futureSnapshot) {
        if (futureSnapshot.connectionState == ConnectionState.waiting) {
          return loadingCircularAndText('Finding players...');
        }

        if (futureSnapshot.hasError) {
          debugPrint(
              'PlayersPage: FutureBuilder error: ${futureSnapshot.error}');
          return ErrorWithBackButton(
              errorMessage: futureSnapshot.error.toString());
        }

        final playerIds = futureSnapshot.data ?? [];

        if (playerIds.isEmpty) {
          return Scaffold(
            appBar: AppBar(
              title: Text('No Players Found',
                  style: TextStyle(fontSize: fontSizeLarge)),
              leading: goBackIconButton(context),
              actions: [
                if (_hasUpdates)
                  IconButton(
                    tooltip: 'Refresh players',
                    onPressed: _initializeFuture,
                    icon: Icon(Icons.refresh,
                        size: iconSizeLarge, color: Colors.blue),
                  ),
                IconButton(
                  tooltip: 'Modify Search Criterias',
                  onPressed: () {
                    showDialog<PlayerSearchCriterias>(
                      context: context,
                      builder: (BuildContext context) {
                        return playerSearchDialogBox(
                          inputPlayerSearchCriterias: _currentSearchCriterias,
                        );
                      },
                    ).then((playerSearchCriterias) {
                      if (playerSearchCriterias != null) {
                        _currentSearchCriterias = playerSearchCriterias;
                        _initializeFuture();
                      }
                    });
                  },
                  icon: Icon(Icons.person_search, color: Colors.green),
                ),
              ],
            ),
            drawer: widget.isReturningPlayer ? null : const AppDrawer(),
            body: Center(
                child: Text(
              'No players match the criteria.',
              style: TextStyle(fontSize: fontSizeMedium),
            )),
          );
        }

        return LiveBuilder<List<Player>>(
          id: futureSnapshot.data,
          open: () => _playerService.getPlayersStream(
              playerIds, _currentSearchCriterias, user),
          builder: (context, streamSnapshot) {
            if (streamSnapshot.connectionState == ConnectionState.waiting &&
                !streamSnapshot.hasData) {
              return loadingCircularAndText('Loading players...');
            }

            if (streamSnapshot.hasError) {
              return ErrorWithBackButton(
                  errorMessage: streamSnapshot.error.toString());
            }

            final allPlayers = streamSnapshot.data ?? [];
            final players = _hideRemovedPlayers
                ? allPlayers
                    .where((player) => !widget
                        .playerSearchCriterias.idPlayerRemove
                        .contains(player.id))
                    .toList()
                : allPlayers;

            return Scaffold(
              appBar: AppBar(
                title: players.isEmpty
                    ? Text('No Players Found',
                        style: TextStyle(fontSize: fontSizeLarge))
                    : players.length == 1
                        ? PlayerNameTooltip(player: players.first)
                        : Text(
                            '${players.length} Players',
                            style: TextStyle(fontSize: fontSizeLarge),
                          ),
                leading: goBackIconButton(context),
                actions: [
                  if (_hasUpdates)
                    IconButton(
                      tooltip: 'Refresh page',
                      onPressed: _initializeFuture,
                      icon: Icon(Icons.refresh,
                          size: iconSizeLarge, color: Colors.blue),
                    ),
                  if (widget.playerSearchCriterias.idPlayerRemove.isNotEmpty)
                    IconButton(
                      tooltip: 'Show/Hide removed players',
                      onPressed: () {
                        setState(() {
                          _hideRemovedPlayers = !_hideRemovedPlayers;
                        });
                      },
                      icon: Icon(
                          _hideRemovedPlayers
                              ? Icons.visibility_off
                              : Icons.visibility,
                          color: Colors.green),
                    ),
                  if (players.length == 1) ...[
                    if (players[0].isEmbodiedByCurrentUser)
                      PlayerUserPointsButton(player: players[0]),
                    if (players.length == 1 && players[0].userName != null)
                      PlayerEmbodiedOffersButton(player: players[0]),
                  ],
                  IconButton(
                    tooltip: 'Modify Search Criterias',
                    onPressed: () {
                      showDialog<PlayerSearchCriterias>(
                        context: context,
                        builder: (BuildContext context) {
                          return playerSearchDialogBox(
                            inputPlayerSearchCriterias: _currentSearchCriterias,
                          );
                        },
                      ).then((playerSearchCriterias) {
                        if (playerSearchCriterias != null) {
                          _currentSearchCriterias = playerSearchCriterias;
                          _initializeFuture();
                        }
                      });
                    },
                    icon: Icon(Icons.person_search,
                        size: iconSizeLarge, color: Colors.green),
                  ),
                  PlayerSortButton(
                    players: allPlayers,
                    onSort: () => setState(() {}),
                  ),
                ],
              ),
              drawer: (widget.isReturningPlayer || players.length == 1)
                  ? null
                  : const AppDrawer(),
              body: MaxWidthContainer(
                child: ListView.builder(
                  itemCount: players.length,
                  itemBuilder: (context, index) {
                    final Player player = players[index];
                    return PlayerCard(
                      player: player,
                      index: players.length == 1 ? null : index + 1,
                      isExpanded: players.length == 1 ? true : false,
                      isReturningPlayer: widget.isReturningPlayer,
                    );
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}
