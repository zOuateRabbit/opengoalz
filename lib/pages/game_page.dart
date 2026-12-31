import 'package:flutter/material.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/events/event.dart';
import 'package:opengoalz/models/game/class/game.dart';
import 'package:opengoalz/models/game/game_card.dart';
import 'package:opengoalz/models/game/gameDetailsTab.dart';
import 'package:opengoalz/models/game/gameStatsTab.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/models/teamcomp/teamCompMainTab.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/error_with_back_button.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';
import 'package:opengoalz/widgets/tab_widget_with_icon.dart';
import 'package:provider/provider.dart';
import 'package:opengoalz/models/game/game_service.dart';

class GamePage extends StatefulWidget {
  final int idGame;
  final int? idSelectedClub;
  const GamePage({super.key, required this.idGame, this.idSelectedClub});

  static Route<void> route(int idGame, int? idSelectedClub) {
    return MaterialPageRoute(
      builder: (context) =>
          GamePage(idGame: idGame, idSelectedClub: idSelectedClub),
    );
  }

  @override
  State<StatefulWidget> createState() {
    return _HomePageState();
  }
}

class _HomePageState extends State<GamePage> {
  late Stream<Game> _gameStream;
  late final Profile currentUser;

  @override
  void initState() {
    super.initState();
    currentUser = Provider.of<UserSessionProvider>(context, listen: false).user;

    _gameStream = GameService()
        .streamGame(widget.idGame, widget.idSelectedClub, currentUser);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Game>(
        stream: _gameStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return loadingCircularAndText('Loading game...');
          } else if (snapshot.hasError) {
            return ErrorWithBackButton(errorMessage: snapshot.error.toString());
          } else if (!snapshot.hasData || snapshot.data == null) {
            return ErrorWithBackButton(errorMessage: 'No data available');
          } else {
            final Game game = snapshot.data!;

            return Scaffold(
              appBar: AppBar(
                title: game.getGameResultRow(context),
                leading: goBackIconButton(context),
              ),
              body: Center(
                child: Container(
                  constraints: BoxConstraints(
                      maxWidth: maxWidth), // Set your desired maximum width
                  child: DefaultTabController(
                      length: 3, // Number of tabs
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TabBar(
                            tabs: [
                              buildTabWithIcon(
                                  icon: Icons.preview, text: 'Details'),
                              buildTabWithIcon(
                                  icon: Icons.group, text: 'Teams'),
                              buildTabWithIcon(icon: iconStats, text: 'Stats'),
                            ],
                          ),
                          Expanded(
                            child: TabBarView(
                              children: [
                                _getGameDetails(context, game),
                                _getTeamCompsTab(context, game),
                                // Text('Teamcomp'),
                                _getGameStats(context, game),
                              ],
                            ),
                          ),
                        ],
                      )),
                ),
              ),
            );
          }
        });
  }

  Widget _getGameDetails(BuildContext context, Game game) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(
            tabs: [
              buildTabWithIcon(icon: Icons.preview, text: 'Details'),
              buildTabWithIcon(icon: Icons.description, text: 'Full Report'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                /// Details of the game
                Column(
                  children: [
                    GameCardWidget(game),
                    formSpacer12,
                    buildListOfEvents(
                        context,
                        game.events
                            .where((GameEvent event) =>
                                event.eventType.toUpperCase() == 'GOAL')
                            .toList(),
                        game,
                        false),
                  ],
                ),

                /// Full report of the game
                Column(
                  children: [
                    formSpacer12,
                    game.getGameResultRow(context, isSpaceEvenly: true),
                    formSpacer12,
                    buildListOfEvents(context, game.events, game, true),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _getTeamCompsTab(BuildContext context, Game game) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(
            tabs: [
              buildTabWithIcon(icon: Icons.join_left, text: game.leftClub.name),
              buildTabWithIcon(
                  icon: Icons.join_right, text: game.rightClub.name),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                /// Teamcomps tab
                for (Club club in [game.leftClub, game.rightClub])
                  // The server hides the line-up of the others until the game starts
                  if (club.selectedTeamComp == null ||
                      (game.dateEnd == null &&
                          club.id != currentUser.selectedClub!.id))
                    Center(
                      child: Column(
                        children: [
                          Icon(Icons.lock, size: 50, color: Colors.grey),
                          Text(
                              'Only the team manager can see the line-up before the game is played'),
                        ],
                      ),
                    )
                  else
                    TeamCompMainTab(
                        context, currentUser, club.selectedTeamComp),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _getGameStats(BuildContext context, Game game) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(
            tabs: [
              buildTabWithIcon(icon: Icons.preview, text: 'Game Stats'),
              buildTabWithIcon(icon: Icons.description, text: 'Player Stats'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                /// Game stats
                gameStatsWidget(game),

                /// Players stats
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.construction, size: 50, color: Colors.grey),
                      SizedBox(height: 10),
                      Text('Work in progress',
                          style: TextStyle(fontSize: 18, color: Colors.grey)),
                    ],
                  ),
                )
              ],
            ),
          ),
        ],
      ),
    );
  }
}
