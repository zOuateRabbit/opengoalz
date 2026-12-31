import 'dart:math';
import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/extensionBuildContext.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/pages/players_page.dart';
import 'package:opengoalz/models/player/widgets/cards/player_card.dart';
import 'package:opengoalz/models/player/widgets/player_icon.dart';
import 'package:opengoalz/models/player/widgets/player_shirt_number_icon.dart';
import 'package:opengoalz/models/player/widgets/player_small_notes_icon.dart';
import 'package:opengoalz/models/player/widgets/player_name_tooltip.dart';
import 'package:opengoalz/models/playerPosition.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/models/playerStatsBest.dart';
import 'package:opengoalz/models/teamcomp/substitutionOrderDialog.dart';
import 'package:opengoalz/models/teamcomp/teamComp.dart';
import 'package:opengoalz/postgresql_requests.dart';

class TeamCompPlayerCard extends StatefulWidget {
  final BuildContext context;
  final double width;
  final PlayerWithPosition playerWithPosition;
  final TeamComp teamComp;

  const TeamCompPlayerCard({
    super.key,
    required this.context,
    required this.width,
    required this.playerWithPosition,
    required this.teamComp,
  });

  @override
  _PlayerTeamCompCardState createState() => _PlayerTeamCompCardState();
}

class _PlayerTeamCompCardState extends State<TeamCompPlayerCard> {
  /// Asks who replaces the player and when, and saves the order
  Future<void> _orderSubstitution(Player playerOut) async {
    final Map<int, String> bench = {
      for (final position in widget.teamComp.playersWithPosition)
        if (position.type == 'Sub' &&
            position.player != null &&
            position.player!.id != playerOut.id)
          position.player!.id: position.player!.getFullName(),
    };
    if (bench.isEmpty) {
      context.showSnackBarError('There is nobody on the bench');
      return;
    }
    final order = await showDialog<SubstitutionOrder>(
      context: context,
      builder: (context) => SubstitutionOrderDialog(
        playerOutName: playerOut.getFullName(),
        bench: bench,
      ),
    );
    if (order == null || !mounted) return;
    await operationInDB(context, 'INSERT', 'game_orders',
        data: {
          'id_teamcomp': widget.teamComp.id,
          'id_player_out': playerOut.id,
          'id_player_in': order.idPlayerIn,
          'minute': order.minute,
          'condition': order.condition,
        },
        messageSuccess:
            '${bench[order.idPlayerIn]} will replace ${playerOut.getFullName()}');
  }

  @override
  Widget build(BuildContext context) {
    /// If there is no player defined at this position, show an add icon
    if (widget.playerWithPosition.player == null) {
      return InkWell(
        onTap: () async {
          final Player? player = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PlayersPage(
                playerSearchCriterias: PlayerSearchCriterias(
                  idClub: [widget.teamComp.idClub],
                  idPlayerRemove: widget.teamComp.playersWithPosition
                      .map((e) => e.player?.id)
                      .whereType<int>()
                      .toList(),
                ),
                isReturningPlayer: true,
              ),
            ),
          );
          if (player != null) {
            if (!context.mounted) return;
            await operationInDB(
              context,
              'UPDATE',
              'games_teamcomp',
              data: {widget.playerWithPosition.database: player.id},
              matchCriteria: {'id': widget.teamComp.id},
              messageSuccess:
                  'Successfully added ${player.firstName} ${player.lastName} to the line-up',
            );
            if (!mounted) return;
            setState(() {
              widget.playerWithPosition.player = player;
            });
          }
        },
        child: Card(
          elevation: 5.0,
          child: Icon(
            Icons.add,
            color: Colors.green,
            size: iconSizeLarge,
          ),
        ),
      );
    }
    Player player = widget.playerWithPosition.player!;

    return InkWell(
      onTap: () async {
        await showDialog(
          context: context,
          builder: (context) {
            return AlertDialog(
              title:
                  Text('Current player for ${widget.playerWithPosition.name}'),
              content: SizedBox(
                width: min(MediaQuery.of(context).size.width, maxWidth),
                child: SingleChildScrollView(
                  child: PlayerCard(
                    player: player,
                    isExpanded: true,
                  ),
                ),
              ),
              actions: [
                if (!widget.teamComp.isPlayed)
                  TextButton(
                    child: persoRowWithIcon(
                        Icons.swap_horiz, 'Replace during the game'),
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await _orderSubstitution(player);
                    },
                  ),
                TextButton(
                  child: persoRowWithIcon(Icons.person_remove, 'Remove',
                      color: Colors.red),
                  onPressed: () async {
                    await operationInDB(context, 'UPDATE', 'games_teamcomp',
                        data: {widget.playerWithPosition.database: null},
                        matchCriteria: {'id': widget.teamComp.id},
                        messageSuccess:
                            'Successfully removed ${player.getFullName()} from the line-up');
                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                  },
                ),
                TextButton(
                  child: persoCancelRow(text: 'Close'),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
              ],
            );
          },
        );
      },
      child: SizedBox(
        width: widget.width,
        height: widget.width * 1.2,
        child: Card(
          margin: const EdgeInsets.all(2),
          elevation: 3.0,
          // Drawn at one size, then scaled to the size of the field
          child: FittedBox(
              child: SizedBox(
                  width: 84,
                  height: 101,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          player.getAgeWidgetSmall(),
                          PlayerShirtNumberIcon(player: player),
                        ],
                      ),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          player.gamePlayerStatsBest != null
                              ? buildStarIcon(
                                  player.gamePlayerStatsBest!.stars, 30)
                              : PlayerIcon(
                                  player: player,
                                  size: 30,
                                ),
                          PlayerNameTooltip(
                            player: player,
                            fontSize: fontSizeSmall,
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          PlayerSmallNotesIcon(player: player),
                        ],
                      ),
                    ],
                  ))),
        ),
      ),
    );
  }
}
