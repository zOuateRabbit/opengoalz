import 'dart:async';

import 'package:flutter/material.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/club/others/clubCashListTile.dart';
import 'package:opengoalz/models/player/dialogs/playerSearchDialogBox.dart';
import 'package:opengoalz/models/player/widgets/cards/player_card.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';
import 'package:opengoalz/widgets/tab_widget_with_icon.dart';
import 'package:opengoalz/models/player/services/player_service.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/pages/players_page.dart';
import 'package:opengoalz/widgets/appDrawer.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:provider/provider.dart';

import '../constants.dart';

class TransferPage extends StatefulWidget {
  final int idClub;
  const TransferPage({super.key, required this.idClub});

  static Route<void> route(int idClub) {
    return MaterialPageRoute<void>(
      builder: (context) => TransferPage(idClub: idClub),
    );
  }

  @override
  State<TransferPage> createState() => _TransferPageState();
}

class _TransferPageState extends State<TransferPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late Stream<List<Player>> _playersStream;
  late final Profile currentUser;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    currentUser = Provider.of<UserSessionProvider>(context, listen: false).user;

    _playersStream =
        PlayerService().streamTransfers(widget.idClub, currentUser);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Player>>(
        stream: _playersStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return loadingCircularAndText('Loading transfers...');
          } else if (snapshot.hasError) {
            return Center(
              child: Text('ERROR: ${snapshot.error}',
                  style: TextStyle(fontSize: fontSizeMedium)),
            );
          } else {
            final players = snapshot.data ?? [];
            final playersSell = players
                .where((player) => player.idClub == widget.idClub)
                .toList();
            final playersBuy = players
                .where((player) => player.idClub != widget.idClub)
                .toList();
            return Scaffold(
                appBar: AppBar(
                  title: Text(
                    'Transfer Page',
                    style: TextStyle(
                      fontSize: fontSizeLarge,
                    ),
                  ),
                  leading: goBackIconButton(context),
                  actions: [
                    IconButton(
                      tooltip: 'Search for players',
                      onPressed: () {
                        showDialog<PlayerSearchCriterias>(
                          context: context,
                          builder: (BuildContext context) {
                            return playerSearchDialogBox(
                              inputPlayerSearchCriterias:
                                  PlayerSearchCriterias(),
                            );
                          },
                        ).then((playerSearchCriterias) {
                          if (playerSearchCriterias != null) {
                            if (!context.mounted) return;
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => PlayersPage(
                                  playerSearchCriterias: playerSearchCriterias,
                                ),
                              ),
                            );
                          }
                        });
                      },
                      icon: Icon(Icons.person_search,
                          size: iconSizeMedium, color: Colors.green),
                    ),
                  ],
                ),
                drawer: AppDrawer(),
                body: MaxWidthContainer(
                  child: Column(
                    children: [
                      getClubCashListTile(context, currentUser.selectedClub!),
                      TabBar(
                        controller: _tabController,
                        tabs: [
                          buildTabWithIcon(
                              icon: Icons.local_offer,
                              text: 'Sell (${playersSell.length})'),
                          buildTabWithIcon(
                              icon: Icons.shopping_cart,
                              text: 'Buy (${playersBuy.length})'),
                        ],
                      ),
                      Expanded(
                        child:
                            TabBarView(controller: _tabController, children: [
                          _playersTransferWidget(playersSell),
                          _playersTransferWidget(playersBuy),
                        ]),
                      ),
                    ],
                  ),
                ));
            // }
          }
        });
  }

  Widget _playersTransferWidget(List<Player> players) {
    if (players.isEmpty) {
      return Center(
        child: Text('No active transfers found',
            style: TextStyle(fontSize: fontSizeMedium)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ListView.builder(
            itemCount: players.length,
            itemBuilder: (context, index) {
              final Player player = players[index];
              return InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PlayersPage(
                        playerSearchCriterias:
                            PlayerSearchCriterias(idPlayer: [player.id]),
                      ),
                    ),
                  );
                },
                child: PlayerCard(
                    player: player,
                    index: players.length == 1 ? 0 : index + 1,
                    isExpanded: players.length == 1 ? true : false),
              );
            },
          ),
        )
      ],
    );
  }
}
