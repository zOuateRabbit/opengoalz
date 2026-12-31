import 'package:flutter/material.dart';
import 'dart:math';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/game/class/game.dart';
import 'package:opengoalz/models/game/game_card.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/pages/game_page.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/graph_widget.dart';
import 'package:opengoalz/widgets/error_with_back_button.dart';
import 'package:provider/provider.dart';
import 'package:opengoalz/models/game/game_service.dart';

class PlayerGamesTab extends StatefulWidget {
  final Player player;

  const PlayerGamesTab(this.player, {super.key});

  @override
  _PlayerGamesTabState createState() => _PlayerGamesTabState();
}

class _PlayerGamesTabState extends State<PlayerGamesTab> {
  late Stream<List<Game>> _gamesStream;
  int? _selectedSeasonNumber;

  @override
  void initState() {
    super.initState();
    _gamesStream = GameService().streamPlayerGames(widget.player.id,
        Provider.of<UserSessionProvider>(context, listen: false).user);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: _gamesStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return loadingCircularAndText('Loading Games Played...');
        } else if (snapshot.hasError) {
          return ErrorWithBackButton(errorMessage: snapshot.error.toString());
        } else if (snapshot.data?.isEmpty ?? true) {
          return Center(
              child: Text('No games played yet',
                  style: TextStyle(fontSize: fontSizeMedium)));
        } else {
          List<Game> games = snapshot.data!;
          final int minSeasonNumber =
              games.map((game) => game.seasonNumber).reduce(min);
          final int maxSeasonNumber =
              games.map((game) => game.seasonNumber).reduce(max);
          _selectedSeasonNumber ??= maxSeasonNumber;
          List<Game> filteredGames = games
              .where((game) => game.seasonNumber == _selectedSeasonNumber)
              .toList();
          Game? bestSeasonGame = filteredGames.isNotEmpty
              ? filteredGames.reduce((a, b) =>
                  a.playerGameBestStats!.gamePlayerStatsBest!.sumWeights >
                          b.playerGameBestStats!.gamePlayerStatsBest!.sumWeights
                      ? a
                      : b)
              : null;
          return Column(
            children: [
              /// Season Selector and Summary
              ListTile(
                leading: Icon(Icons.calendar_today,
                    color: Colors.green, size: iconSizeMedium),
                title: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Season ',
                            style: TextStyle(fontSize: fontSizeMedium)),
                        Text(
                          _selectedSeasonNumber.toString(),
                          style: TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                              fontSize: fontSizeMedium),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Previous season',
                          icon: Icon(Icons.remove,
                              color: _selectedSeasonNumber! <= minSeasonNumber
                                  ? Colors.grey
                                  : Colors.green),
                          onPressed: _selectedSeasonNumber! <= minSeasonNumber
                              ? null
                              : () {
                                  _selectedSeasonNumber =
                                      _selectedSeasonNumber! - 1;
                                  setState(() {});
                                },
                        ),
                        IconButton(
                          tooltip: 'Next season',
                          icon: Icon(Icons.add,
                              color: _selectedSeasonNumber == maxSeasonNumber
                                  ? Colors.grey
                                  : Colors.green),
                          onPressed: _selectedSeasonNumber == maxSeasonNumber
                              ? null
                              : () {
                                  _selectedSeasonNumber =
                                      _selectedSeasonNumber! + 1;
                                  setState(() {});
                                },
                        ),
                      ],
                    ),
                  ],
                ),
                subtitle: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.sports_soccer,
                            color: Colors.green, size: iconSizeSmall),
                        Text(' Games played: ',
                            style: TextStyle(fontSize: fontSizeSmall)),
                        Text(filteredGames.length.toString(),
                            style: TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                                fontSize: fontSizeMedium)),
                      ],
                    ),
                    bestSeasonGame == null
                        ? Text('No Games played this season',
                            style: TextStyle(fontSize: fontSizeSmall))
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(' Best season game: ',
                                  style: TextStyle(fontSize: fontSizeSmall)),
                              InkWell(
                                child: Text(
                                  'Weight: ${bestSeasonGame.playerGameBestStats!.gamePlayerStatsBest!.sumWeights}',
                                  style: TextStyle(
                                      color: Colors.green,
                                      fontWeight: FontWeight.bold,
                                      fontSize: fontSizeSmall),
                                ),
                                onTap: () {
                                  showDialog(
                                    context: context,
                                    builder: (BuildContext context) {
                                      final chartData = ChartData(
                                        title: 'Game Weights Evolution',
                                        yValues: [
                                          games
                                              .map((game) => game
                                                  .playerGameBestStats!
                                                  .gamePlayerStatsBest!
                                                  .sumWeights)
                                              .toList(),
                                        ],
                                        typeXAxis: XAxisType.weekHistory,
                                      );

                                      return ChartDialogBox(
                                          chartData: chartData);
                                    },
                                  );
                                },
                              ),
                              InkWell(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.stars,
                                        color: Colors.yellow,
                                        size: iconSizeSmall),
                                    Text(
                                      bestSeasonGame.playerGameBestStats!
                                          .gamePlayerStatsBest!.stars
                                          .toString(),
                                      style: TextStyle(
                                          color: Colors.yellow,
                                          fontWeight: FontWeight.bold,
                                          fontSize: fontSizeMedium),
                                    ),
                                  ],
                                ),
                                onTap: () {
                                  showDialog(
                                    context: context,
                                    builder: (BuildContext context) {
                                      final chartData = ChartData(
                                        title: 'Stars Evolution',
                                        yValues: [
                                          games
                                              .map((game) => game
                                                  .playerGameBestStats!
                                                  .gamePlayerStatsBest!
                                                  .stars)
                                              .toList(),
                                        ],
                                        typeXAxis: XAxisType.weekHistory,
                                      );

                                      return ChartDialogBox(
                                          chartData: chartData);
                                    },
                                  );
                                },
                              ),
                            ],
                          ),
                  ],
                ),
                shape: shapePersoRoundedBorder(Colors.green, 3),
              ),
              Expanded(
                child: filteredGames.isEmpty
                    ? Center(
                        child: Text('No games this season',
                            style: TextStyle(fontSize: fontSizeMedium)))
                    : ListView.builder(
                        itemCount: filteredGames.length,
                        itemBuilder: (context, index) {
                          final Game game = filteredGames[index];
                          return InkWell(
                            onTap: () {
                              Navigator.of(context)
                                  .push(GamePage.route(game.id, 0));
                            },
                            child: GameCardWidget(game),
                          );
                        },
                      ),
              ),
            ],
          );
        }
      },
    );
  }
}
