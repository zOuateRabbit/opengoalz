import 'dart:async';
import 'package:flutter/material.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/functions/stringFunctions.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/league/league.dart';
import 'package:opengoalz/models/league/page/games_tab/league_page_games_tab.dart';
import 'package:opengoalz/models/league/page/main_tab/league_page_main_tab.dart';
import 'package:opengoalz/models/league/page/league_page_open_related_leagues.dart';
import 'package:opengoalz/models/league/page/stats_tab/league_page_stats_tab.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/error_with_back_button.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';
import 'package:opengoalz/widgets/perso_alert_dialog_box.dart';
import 'package:opengoalz/widgets/tab_widget_with_icon.dart';
import 'package:provider/provider.dart';
import 'package:opengoalz/models/league/league_service.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import '../../../constants.dart';

class LeaguePage extends StatefulWidget {
  final int idLeague;
  final int? idSelectedClub;
  final int? seasonNumber;
  final bool isReturningBotClub;

  const LeaguePage({
    super.key,
    required this.idLeague,
    this.idSelectedClub,
    this.seasonNumber,
    this.isReturningBotClub = false,
  });

  static Route<Club?> route(int idLeague,
      {int? idClub, bool isReturningBotClub = false}) {
    return MaterialPageRoute<Club?>(
      builder: (context) => LeaguePage(
        idLeague: idLeague,
        idSelectedClub: idClub,
        isReturningBotClub: isReturningBotClub,
      ),
    );
  }

  @override
  State<LeaguePage> createState() => _RankingPageState();
}

class _RankingPageState extends State<LeaguePage> {
  late Stream<League> _leagueStream;
  late int _selectedSeason;

  @override
  void initState() {
    super.initState();
    _leagueStream = _streamLeague(widget.seasonNumber);
  }

  void _openSeason(int seasonNumber) {
    setState(() {
      _leagueStream = _streamLeague(seasonNumber);
    });
  }

  /// [seasonNumber] null: the current season
  Stream<League> _streamLeague(int? seasonNumber) => LeagueService()
          .streamLeague(widget.idLeague,
              Provider.of<UserSessionProvider>(context, listen: false).user,
              season: seasonNumber, idSelectedClub: widget.idSelectedClub)
          .map((league) {
        _selectedSeason = league.selectedSeasonNumber!;
        return league;
      });

  Future<void> _showSeasonInputDialog(League league) async {
    final TextEditingController seasonController = TextEditingController();

    await showDialog(
      context: context,
      builder: (BuildContext context) {
        // Use StatefulBuilder to manage the state of the dialog's content
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setStateDialog) {
            // Calculate validity inside the builder so it re-evaluates on setStateDialog
            final int? parsedSeason = int.tryParse(seasonController.text);
            final bool isSeasonInputValid = parsedSeason != null &&
                parsedSeason > 0 &&
                parsedSeason != league.selectedSeasonNumber;

            return persoAlertDialogWithConstrainedContent(
              title: Text('Modify Selected Season',
                  style: TextStyle(fontSize: fontSizeLarge)),
              content: Column(
                children: [
                  ListTile(
                      leading: Icon(Icons.info,
                          color: Colors.green, size: iconSizeMedium),
                      title: Text(
                        league.selectedSeasonNumber.toString(),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: fontSizeMedium,
                        ),
                      ),
                      subtitle: Text(
                        'Currently selected season',
                        style: styleItalicBlueGrey.copyWith(
                            fontSize: fontSizeSmall),
                      ),
                      shape: shapePersoRoundedBorder(Colors.green)),
                  TextField(
                    controller: seasonController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: 'Select a season number',
                      hintStyle: TextStyle(fontSize: fontSizeSmall),
                    ),
                    onChanged: (value) {
                      // Trigger a rebuild of the dialog's state when text changes
                      setStateDialog(() {});
                    },
                  ),
                ],
              ),
              actions: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pop(); // Close the dialog
                      },
                      child: persoCancelRow(),
                    ),
                    TextButton(
                      onPressed: isSeasonInputValid
                          ? () {
                              // parsedSeason is already calculated and validated
                              _openSeason(parsedSeason);
                              Navigator.of(context).pop(); // Close the dialog
                            }
                          : null, // Button is disabled if input is not valid
                      child: persoValidRow(
                        isSeasonInputValid
                            ? 'Open Season $parsedSeason'
                            : 'Invalid Season',
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
    // Dispose the controller after the dialog is closed
    seasonController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<League>(
      stream: _leagueStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return loadingCircularAndText('Loading League...');
        } else if (snapshot.hasError) {
          return ErrorWithBackButton(
            errorMessage: 'Error loading league: ${snapshot.error}',
          );
        } else if (!snapshot.hasData) {
          return ErrorWithBackButton(
            errorMessage: 'No league data available',
          );
        } else {
          League league = snapshot.data!;
          return Scaffold(
            appBar: AppBar(
              title: Row(
                children: [
                  Tooltip(
                      message:
                          '${positionWithIndex(league.number)} league of ${positionWithIndex(league.level)} division of ${league.continent}',
                      child: Text('League ${league.name.toString()}',
                          style: TextStyle(fontSize: fontSizeLarge))),
                ],
              ),
              leading: goBackIconButton(context),
              actions: [
                /// Refresh button to reload the league data
                IconButton(
                  tooltip: 'Refresh Page',
                  icon: Icon(
                    Icons.refresh,
                    size: iconSizeLarge,
                    color: Colors.green,
                  ),
                  onPressed: () {
                    _openSeason(_selectedSeason);
                  },
                ),

                /// Change season button
                IconButton(
                  tooltip: 'Previous Season',
                  icon: Icon(
                    Icons.arrow_back,
                    size: iconSizeLarge,
                    color: Colors.green,
                  ),
                  onPressed: () {
                    if (_selectedSeason > 1) {
                      _openSeason(_selectedSeason - 1);
                    }
                  },
                ),
                TextButton(
                  onPressed: () {
                    _showSeasonInputDialog(league);
                  },
                  child: Tooltip(
                    message: 'Season Number',
                    waitDuration: Duration(milliseconds: 500),
                    child: Text('S${league.selectedSeasonNumber}',
                        style: TextStyle(
                            fontSize: iconSizeSmall,
                            color: Colors.green,
                            fontWeight: FontWeight.bold)),
                  ),
                ),

                IconButton(
                  tooltip: 'Next Season',
                  icon: Icon(
                    Icons.arrow_forward,
                    size: iconSizeLarge,
                    color: Colors.green,
                  ),
                  onPressed: () {
                    _openSeason(_selectedSeason + 1);
                  },
                ),

                /// Open other related leagues
                IconButton(
                  tooltip: 'Open related leagues',
                  icon: Icon(
                    Icons.dataset_linked,
                    size: iconSizeLarge,
                    color: Colors.green,
                  ),
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (BuildContext context) {
                        return persoAlertDialogWithConstrainedContent(
                          title: Text(
                            'Related Leagues',
                            style: TextStyle(fontSize: fontSizeLarge),
                          ),
                          content:
                              LeagueOtherLeaguesSelectionWidget(league: league),
                          actions: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                  },
                                  child: Row(
                                    children: [
                                      Icon(Icons.close,
                                          color: Colors.red,
                                          size: iconSizeSmall),
                                      Text('Close'),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ],
            ),
            body: _selectedSeason > league.seasonNumber
                ? ErrorWithBackButton(
                    errorMessage:
                        'Selected season $_selectedSeason is greater than the current season ${league.seasonNumber}. Please select a valid season.',
                  )
                : MaxWidthContainer(
                    child: DefaultTabController(
                      length: 3,
                      child: Column(
                        children: [
                          TabBar(
                            tabs: [
                              buildTabWithIcon(
                                  icon: Icons.format_list_numbered,
                                  text: 'Rankings'),
                              buildTabWithIcon(
                                  icon: Icons.event, text: 'Games'),
                              buildTabWithIcon(icon: iconStats, text: 'Stats'),
                            ],
                          ),
                          Expanded(
                            child: TabBarView(
                              children: [
                                /// League main tab
                                LeaguePageMainTab(
                                    league: league,
                                    isReturningBotClub:
                                        widget.isReturningBotClub),

                                /// Games tab
                                LeaguePageGamesTab(league: league),

                                /// Stats tab
                                LeaguePageStatsTab(league: league),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          );
        }
      },
    );
  }
}
