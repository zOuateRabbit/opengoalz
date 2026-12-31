import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/dialogs/playerSearchDialogBox.dart';
import 'package:opengoalz/models/player/player_sort.dart';
import 'package:opengoalz/models/player/services/player_list_controller.dart';
import 'package:opengoalz/models/player/services/player_service.dart';
import 'package:opengoalz/models/player/widgets/cards/player_card.dart';
import 'package:opengoalz/models/player/widgets/player_embodied_offers_button.dart';
import 'package:opengoalz/models/player/widgets/player_name_tooltip.dart';
import 'package:opengoalz/models/player/widgets/player_user_points_button.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/appDrawer.dart';
import 'package:opengoalz/widgets/error_with_back_button.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:opengoalz/widgets/player_sort_button.dart';
import 'package:provider/provider.dart';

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
  late PlayerSearchCriterias _criterias = widget.playerSearchCriterias;
  PlayerSort? _sort;
  bool _hideRemovedPlayers = true;

  late final PlayerListController _list = PlayerListController(
    fetch: (offset, limit) => _playerService.fetchPlayers(
      _criterias,
      Provider.of<UserSessionProvider>(context, listen: false).user,
      sort: _sort,
      offset: offset,
      limit: limit,
    ),
    watch: _playerService.watchPlayers,
  );

  @override
  void initState() {
    super.initState();
    _list.reload();
  }

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await _list.reload();
    if (!mounted || _list.error == null) return;
    context.showSnackBarError('Could not refresh the players');
  }

  Future<void> _changeCriterias() async {
    final criterias = await showDialog<PlayerSearchCriterias>(
      context: context,
      builder: (context) =>
          playerSearchDialogBox(inputPlayerSearchCriterias: _criterias),
    );
    if (criterias == null || !mounted) return;
    _criterias = criterias;
    _list.reload(fromStart: true);
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _list, builder: _buildPage);

  Widget _buildPage(BuildContext context, Widget? _) {
    if (!_list.isLoaded) return loadingCircularAndText('Finding players...');
    if (_list.error != null && _list.players.isEmpty) {
      return ErrorWithBackButton(errorMessage: _list.error.toString());
    }

    // The players already in the line-up, for instance
    final removed = _hideRemovedPlayers
        ? widget.playerSearchCriterias.idPlayerRemove
        : const <int>[];
    final players = [
      for (final player in _list.players)
        if (!removed.contains(player.id)) player
    ];
    final total = _list.total - (_list.players.length - players.length);
    final Player? onlyPlayer = total == 1 ? players.firstOrNull : null;

    return Scaffold(
      appBar: AppBar(
        title: onlyPlayer != null
            ? PlayerNameTooltip(player: onlyPlayer)
            : Text(total == 0 ? 'No Players Found' : '$total Players',
                style: TextStyle(fontSize: fontSizeLarge)),
        leading: goBackIconButton(context),
        actions: [
          IconButton(
            tooltip: 'Refresh players',
            onPressed: _refresh,
            icon: Icon(Icons.refresh, size: iconSizeLarge, color: Colors.green),
          ),
          if (widget.playerSearchCriterias.idPlayerRemove.isNotEmpty)
            IconButton(
              tooltip: 'Show/Hide removed players',
              onPressed: () =>
                  setState(() => _hideRemovedPlayers = !_hideRemovedPlayers),
              icon: Icon(
                  _hideRemovedPlayers ? Icons.visibility_off : Icons.visibility,
                  color: Colors.green),
            ),
          if (onlyPlayer != null) ...[
            if (onlyPlayer.isEmbodiedByCurrentUser)
              PlayerUserPointsButton(player: onlyPlayer),
            if (onlyPlayer.userName != null)
              PlayerEmbodiedOffersButton(player: onlyPlayer),
          ],
          IconButton(
            tooltip: 'Modify Search Criterias',
            onPressed: _changeCriterias,
            icon: Icon(Icons.person_search,
                size: iconSizeLarge, color: Colors.green),
          ),
          if (total > 1)
            PlayerSortButton(
              onSort: (sort) {
                _sort = sort;
                _list.reload(fromStart: true);
              },
            ),
        ],
      ),
      drawer: (widget.isReturningPlayer || onlyPlayer != null)
          ? null
          : const AppDrawer(),
      body: total == 0
          ? Center(
              child: Text(
              'No players match the criteria.',
              style: TextStyle(fontSize: fontSizeMedium),
            ))
          : MaxWidthContainer(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: players.length + (_list.hasMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == players.length) return _buildEnd();
                    final player = players[index];
                    return PlayerCard(
                      key: ValueKey(player.id),
                      player: player,
                      index: onlyPlayer != null ? null : index + 1,
                      isExpanded: onlyPlayer != null,
                      isReturningPlayer: widget.isReturningPlayer,
                    );
                  },
                ),
              ),
            ),
    );
  }

  /// The end of the players already loaded: loads the next ones when it shows
  Widget _buildEnd() {
    if (_list.error != null) {
      return TextButton(
        onPressed: _list.reload,
        child: const Text('Could not load the next players. Try again'),
      );
    }
    _list.loadMore();
    return const Padding(
      padding: EdgeInsets.all(12),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}
