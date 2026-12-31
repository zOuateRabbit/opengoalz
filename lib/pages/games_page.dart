import 'package:flutter/material.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/game/game_card.dart';
import 'package:opengoalz/pages/game_page.dart';
import 'package:opengoalz/pages/teamCompPage.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/error_with_back_button.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';
import 'package:opengoalz/widgets/page_title.dart';
import 'package:opengoalz/widgets/tab_widget_with_icon.dart';
import 'package:provider/provider.dart';
import 'package:opengoalz/models/game/game_service.dart';
import 'package:opengoalz/models/game/class/game.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';

import '../constants.dart';
import '../models/club/class/club_widgets.dart';

class GamesPage extends StatefulWidget {
  final int idClub;
  final int? seasonNumber;
  const GamesPage({super.key, required this.idClub, this.seasonNumber});

  static Route<void> route(int idClub) {
    return MaterialPageRoute(
      builder: (context) => GamesPage(idClub: idClub),
    );
  }

  @override
  State<GamesPage> createState() => _HomePageState();
}

class _HomePageState extends State<GamesPage> {
  late Stream<Club> _clubStream;
  int?
      _seasonNumberForStream; // Season number of the games of the club to display
  late int
      _seasonNumberDisplayed; // Season number of the games of the club to display

  @override
  void initState() {
    super.initState();

    _seasonNumberForStream = widget.seasonNumber;
    _clubStream = _loadClubGames();
  }

  Stream<Club> _loadClubGames() {
    final season = _seasonNumberForStream;
    return GameService()
        .streamClubGames(widget.idClub,
            Provider.of<UserSessionProvider>(context, listen: false).user,
            season: season)
        .map((club) {
      _seasonNumberDisplayed = season ??
          club.games.firstOrNull?.seasonNumber ??
          club.seasonNumber ??
          1;
      return club;
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Club>(
        stream: _clubStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return loadingCircularAndText('Loading games...');
          } else if (snapshot.hasError) {
            return ErrorWithBackButton(errorMessage: snapshot.error.toString());
          } else {
            Club club = snapshot.data!;

            final List<Game> gamesCurrent = [];
            final List<Game> gamesIncoming = [];
            final List<Game> gamesPlayed = [];

            /// Loop through games to store them in the right list
            for (Game game in club.games) {
              /// Games for this season

              // Game is not played yet
              if (game.isPlaying == null) {
                gamesIncoming.add(game);
              } else if (game.isPlaying!) {
                gamesCurrent.add(game);
              } else if (game.isPlaying! == false) {
                gamesPlayed.add(game);
              } else {
                throw Exception('Game ${game.id} has no isPlaying value');
              }
            }
            gamesIncoming.sort((a, b) => a.dateStart.compareTo(b.dateStart));
            gamesCurrent.sort((a, b) => a.dateStart.compareTo(b.dateStart));
            gamesPlayed.sort((a, b) => b.dateStart.compareTo(a.dateStart));
            return Scaffold(
              appBar: AppBar(
                title: PageTitle('Games S$_seasonNumberDisplayed',
                    about: getClubNameClickable(context, club)),
                leading: goBackIconButton(context),
                actions: [
                  if (_seasonNumberDisplayed > 1)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Previous season',
                      icon: Icon(Icons.chevron_left,
                          size: iconSizeMedium, color: Colors.green),
                      onPressed: () {
                        setState(() {
                          _seasonNumberForStream = _seasonNumberDisplayed - 1;
                          _clubStream = _loadClubGames();
                        });
                      },
                    ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Back to the current season',
                    icon: Icon(Icons.today,
                        size: iconSizeMedium, color: Colors.green),
                    onPressed: () {
                      setState(() {
                        _seasonNumberForStream = null;
                        _clubStream = _loadClubGames();
                      });
                    },
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Next season',
                    icon: Icon(Icons.chevron_right,
                        size: iconSizeMedium, color: Colors.green),
                    onPressed: () {
                      setState(() {
                        _seasonNumberForStream = _seasonNumberDisplayed + 1;
                        _clubStream = _loadClubGames();
                      });
                    },
                  ),
                ],
              ),
              body: MaxWidthContainer(
                child: DefaultTabController(
                  length: gamesCurrent.isEmpty ? 2 : 3, // Number of tabs
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      /// Level 1 Tabs
                      TabBar(
                        tabs: [
                          /// Played games title
                          buildTabWithIcon(
                              icon: iconGamePlayed,
                              text: 'Played (${gamesPlayed.length})'),

                          /// Current games title
                          if (gamesCurrent.isNotEmpty)
                            buildTabWithIcon(
                                icon: iconGameIsPlaying,
                                text: 'Current (${gamesCurrent.length})'),

                          /// Incoming games title
                          buildTabWithIcon(
                              icon: iconGameNotPlayed,
                              text:
                                  'Incoming (${gamesIncoming.length}+${club.teamComps.length})'),
                        ],
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            /// Played games
                            _buildGameList(gamesPlayed),

                            /// Current games (if exists)
                            if (gamesCurrent.isNotEmpty)
                              _buildGameList(gamesCurrent),

                            /// Incoming games
                            // _buildGameList(gamesIncoming),
                            DefaultTabController(
                              length: 2, // Number of tabs
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TabBar(
                                    tabs: [
                                      // Current season organized games
                                      buildTabWithIcon(
                                          icon: Icons.calendar_month,
                                          text:
                                              'Planned (${gamesIncoming.length})'),

                                      // Current season unorganized games yet
                                      buildTabWithIcon(
                                          icon: Icons.edit_calendar,
                                          text:
                                              'Unplanned (${club.teamComps.length})'),
                                    ],
                                  ),
                                  Expanded(
                                    child: TabBarView(
                                      children: [
                                        _buildGameList(gamesIncoming),
                                        _buildTeamCompList(club),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
        });
  }

  Widget _buildGameList(List<Game> games) {
    if (games.isEmpty) {
      return Center(
        child:
            Text('No games found', style: TextStyle(fontSize: fontSizeMedium)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ListView.builder(
            itemCount: games.length,
            itemBuilder: (context, index) {
              final Game game = games[index];
              return InkWell(
                onTap: () {
                  Navigator.of(context)
                      .push(GamePage.route(game.id, widget.idClub));
                },
                child: GameCardWidget(game),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTeamCompList(Club club) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: ListView.builder(
            itemCount: club.teamComps.length,
            itemBuilder: (context, index) {
              return InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    TeamCompPage.routeWithId(club.teamComps[index].id),
                  );
                },
                child: ListTile(
                  leading: Icon(
                    Icons.sports_soccer_outlined,
                    size: 36,
                    color: Colors.blueGrey,
                  ),
                  title: Text('Week ${club.teamComps[index].weekNumber}',
                      style: TextStyle(fontSize: fontSizeMedium)),
                  subtitle: Row(
                    children: [
                      const Icon(
                        Icons.description,
                        color: Colors.blueGrey,
                      ),
                      Expanded(
                        child: Text(
                          club.teamComps[index].weekNumber <= 10
                              ? 'Round ${club.teamComps[index].weekNumber} of the main league of season ${club.teamComps[index].seasonNumber}'
                              : 'Game ${club.teamComps[index].weekNumber - 10} of the interseason games of season ${club.teamComps[index].seasonNumber}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.blueGrey,
                            fontStyle: FontStyle.italic,
                            fontSize: fontSizeSmall,
                          ),
                        ),
                      ),
                    ],
                  ),
                  trailing: Icon(Icons.arrow_forward_ios),
                  shape: shapePersoRoundedBorder(),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
