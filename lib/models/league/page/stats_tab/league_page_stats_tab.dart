import 'package:flutter/material.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/club/others/getClubNameWidget.dart';
import 'package:opengoalz/models/events/event.dart';
import 'package:opengoalz/models/game/class/game.dart';
import 'package:opengoalz/models/league/league.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/error_with_back_button.dart';
import 'package:opengoalz/widgets/live_builder.dart';
import 'package:opengoalz/widgets/tab_widget_with_icon.dart';
import 'package:provider/provider.dart';

class LeaguePageStatsTab extends StatelessWidget {
  final League league;

  const LeaguePageStatsTab({super.key, required this.league});

  @override
  Widget build(BuildContext context) {
    Map<int, int> playerGoals = {}; // Map of player IDs to goals
    Map<int, int> playerAssists = {}; // Map of player IDs to assists

    // Count the goals and assists by each player
    for (Game game in league.games.where((game) => game.dateEnd != null)) {
      for (GameEvent event in game.events
          .where((event) => event.eventType.toUpperCase() == 'GOAL')) {
        if (event.idPlayer != null) {
          playerGoals[event.idPlayer!] =
              (playerGoals[event.idPlayer!] ?? 0) + 1;
        }
        if (event.idPlayer2 != null) {
          playerAssists[event.idPlayer2!] =
              (playerAssists[event.idPlayer2!] ?? 0) + 1;
        }
      }
    }

    // Sort the players by the number of goals and assists and keep only the top 10
    var sortedPlayerGoals = playerGoals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    sortedPlayerGoals = sortedPlayerGoals.toList();

    var sortedPlayerAssists = playerAssists.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    sortedPlayerAssists = sortedPlayerAssists.toList();

    final playersIds = {...playerGoals.keys, ...playerAssists.keys}.toList()
      ..sort();
    final user = Provider.of<UserSessionProvider>(context, listen: false).user;

    return LiveBuilder<List<Player>>(
        id: playersIds.join(','),
        open: () => supabase
            .from('players')
            .select()
            .inFilter('id', playersIds)
            .then(
                (rows) => rows.map((row) => Player.fromMap(row, user)).toList())
            .asStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return loadingCircularAndText('Loading top scorers and assists');
          } else if (snapshot.hasError) {
            return ErrorWithBackButton(errorMessage: snapshot.error.toString());
          } else if (!snapshot.hasData) {
            return ErrorWithBackButton(errorMessage: 'No data available');
          } else {
            Map<int, Player> players = {
              for (var player in snapshot.data!) player.id: player
            };
            return DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  SizedBox(
                    height: 42, // Set the height as per your requirement
                    child: TabBar(
                      tabs: [
                        buildTabWithIcon(
                            icon: Icons.sports_soccer, text: 'Top Scorers'),
                        buildTabWithIcon(
                            icon: Icons.sports_kabaddi, text: 'Assists'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _displayPlayers(context, sortedPlayerGoals, players),
                        _displayPlayers(context, sortedPlayerAssists, players),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
        });
  }

  Widget _displayPlayers(BuildContext context,
      List<MapEntry<int, int>> sortedPlayers, Map<int, Player> players) {
    if (sortedPlayers.isEmpty) {
      return ErrorWithBackButton(errorMessage: 'No data available');
    }
    return ListView.builder(
      itemCount: sortedPlayers.length,
      itemBuilder: (context, index) {
        MapEntry<int, int> entry = sortedPlayers[index];
        final player = players[entry.key];
        int rank = index + 1;
        int j = index - 1;
        while (j >= 0 && entry.value == sortedPlayers[j].value) {
          rank--;
          j--;
        }
        return ListTile(
          /// Display player rank
          leading: CircleAvatar(
            backgroundColor: rank == 1
                ? Colors.yellow
                : rank == 2
                    ? Colors.grey
                    : rank == 3
                        ? Colors.amber
                        : Colors.blue,
            child: Text(
              '$rank.',
              style: TextStyle(
                  color: Colors.black,
                  fontSize: fontSizeLarge,
                  fontWeight: FontWeight.bold),
            ),
          ),

          /// Display player name
          title: player?.getPlayerNameClickable(context) ??
              const Text('Unknown player'),

          /// Display club name and username
          subtitle: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              player?.idClub == null
                  ? const Text('No club')
                  : ClubNameClickable(idClub: player!.idClub!),
              if (player?.userName != null)
                getUserNameClickable(context, userName: player!.userName!),
            ],
          ),

          /// Show number of goals
          trailing: CircleAvatar(
            backgroundColor: Colors.blueGrey, // Set the background color,
            child: Text(
              '${entry.value}',
              style: TextStyle(
                  fontSize: fontSizeLarge,
                  fontWeight: FontWeight.bold,
                  color: Colors.black),
            ),
          ),
        );
      },
    );
  }
}
