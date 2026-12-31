import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/stringFunctions.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/league/page/league_page.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/pages/games_page.dart';
import 'package:opengoalz/pages/scouts_page/scouts_page.dart';
import 'package:opengoalz/pages/transfer_page.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/small_icon_button.dart';
import 'package:provider/provider.dart';
import 'package:opengoalz/models/player/pages/players_page.dart';
import 'package:opengoalz/models/club/page/club_page.dart';

Widget getClubName(BuildContext context, Club club,
    {bool isRightClub = false}) {
  Profile connectedUser =
      Provider.of<UserSessionProvider>(context, listen: false).user;

  /// If the club belongs to the current user
  bool isMine = connectedUser.clubs
      .map((Club club) => club.id)
      .toList()
      .contains(club.id);

  /// If the club is currently selected
  bool isSelected = connectedUser.selectedClub?.id == club.id;

  /// If the club is the default club
  bool isDefault = connectedUser.idDefaultClub == club.id;

  Color color = isSelected
      ? colorIsSelected
      : isMine
          ? colorIsMine
          : colorDefault;

  Widget text = Text(
    club.name,
    style: TextStyle(
      fontWeight: FontWeight.bold,
      color: color,
      fontSize: fontSizeMedium,
    ),
    overflow: TextOverflow.ellipsis,
    maxLines: 1,
    softWrap: false,
  );

  Icon icon = Icon(
      size: iconSizeSmall,
      isDefault
          ? iconDefaultClub
          : isMine
              ? iconHome
              : club.userName == null
                  ? iconBot
                  : Icons.sports_soccer_outlined,
      color: color);

  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (isRightClub) ...[
        Flexible(child: text),
        const SizedBox(width: 4),
        icon,
      ] else ...[
        icon,
        const SizedBox(width: 4),
        Flexible(child: text),
      ],
    ],
  );
}

/// Clickable widget of the club name
Widget getClubNameClickable(BuildContext context, Club club,
    {bool isRightClub = false}) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment:
        isRightClub ? MainAxisAlignment.end : MainAxisAlignment.start,
    children: [
      Flexible(
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              ClubPage.route(club.id),
            );
          },
          child: getClubName(context, club, isRightClub: isRightClub),
        ),
      ),
    ],
  );
}

Widget getCreationWidget(Club club) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(iconHistory),
      SizedBox(width: 3),
      Text('Since: ${DateFormat.yMMMMd('en_US').format(club.createdAt)}'),
    ],
  );
}

Widget getClubRankingRow(BuildContext context, Club club) {
  return InkWell(
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => LeaguePage(
            idLeague: club.idLeague,
          ),
        ),
      );
    },
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(iconLeague, color: Colors.green, size: iconSizeSmall),
        formSpacer3,
        Flexible(
          child: Text(
              '${positionWithIndex(club.clubData.posLeague)} with ${club.clubData.leaguePoints} points',
              overflow: TextOverflow.ellipsis,
              style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall)),
        ),
      ],
    ),
  );
}

Widget getLastResultsWidget(BuildContext context, Club club) {
  return InkWell(
    onTap: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => GamesPage(
            idClub: club.id,
          ),
        ),
      );
    },
    child: club.lisLastResults.isEmpty
        ? Text(
            'No last results',
            style: TextStyle(
              fontSize: fontSizeSmall,
              fontStyle: FontStyle.italic,
              color: Colors.blueGrey,
            ),
          )
        : Tooltip(
            message: 'Last results (the most recent on the right)',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: club.lisLastResults
                  .sublist(club.lisLastResults.length - 5 >= 0
                      ? club.lisLastResults.length - 5
                      : 0)
                  .map((result) {
                return Icon(Icons.circle,
                    size: (iconSizeSmall / 1.5),
                    color: result == 3
                        ? Colors.green
                        : result == 0
                            ? Colors.red
                            : null); // Icon for victory
              }).toList(),
            ),
          ),
  );
}

Widget getClubResultsVDLRow(Club club) {
  int victories = 0;
  int draws = 0;
  int losses = 0;

  final List<int> results = club.lisLastResults;
  for (final result in results.skip(max(0, results.length - 10))) {
    switch (result) {
      case 3:
        victories++;
        break;
      case 1:
        draws++;
        break;
      case 0:
        losses++;
        break;
      default:
        throw Exception('Invalid result value: $result. Expected 0, 1, or 3.');
    }
  }

  return Tooltip(
    message:
        'Last 10 results: $victories victories / $draws draws / $losses losses',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.emoji_events,
          size: iconSizeSmall,
          color: Colors.amber,
        ),
        formSpacer3,
        Text(
          victories.toString(),
          style: TextStyle(
            fontSize: fontSizeMedium,
            fontWeight: FontWeight.bold,
            color: Colors.green,
          ),
        ),
        Text(' / ', style: TextStyle(fontSize: fontSizeMedium)),
        Text(
          draws.toString(),
          style: TextStyle(
            fontSize: fontSizeMedium,
            fontWeight: FontWeight.bold,
            color: Colors.blueGrey,
          ),
        ),
        Text(' / ', style: TextStyle(fontSize: fontSizeMedium)),
        Text(
          losses.toString(),
          style: TextStyle(
            fontSize: fontSizeMedium,
            fontWeight: FontWeight.bold,
            color: Colors.red,
          ),
        ),
      ],
    ),
  );
}

Widget getClubGoalsForAndAgainstRow(Club club) {
  final int goalsFor = club.clubData.leagueGoalsFor;
  final int goalsAgainst = club.clubData.leagueGoalsAgainst;
  final int goalDifference = goalsFor - goalsAgainst;

  return Tooltip(
    message: 'Goal Difference (Goals For / Against)',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${goalDifference > 0 ? '+' : ''}$goalDifference',
          style: TextStyle(
            fontSize: fontSizeMedium,
            color: goalDifference > 0
                ? Colors.green
                : goalDifference == 0
                    ? Colors.blueGrey
                    : Colors.red,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(' (', style: TextStyle(fontSize: fontSizeMedium)),
        Text(
          goalsFor.toString(),
          style: TextStyle(
            fontSize: fontSizeMedium,
            color: Colors.green,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text('/', style: TextStyle(fontSize: fontSizeMedium)),
        Text(
          goalsAgainst.toString(),
          style: TextStyle(
            fontSize: fontSizeMedium,
            color: Colors.red,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(') ', style: TextStyle(fontSize: fontSizeMedium)),
        Icon(Icons.sports_soccer, size: iconSizeSmall, color: Colors.blueGrey),
      ],
    ),
  );
}

/// Links to the pages of the selected club
Widget getQuickAccessWidget(BuildContext context, Club club, Profile user) {
  final Club selectedClub = user.selectedClub!;
  void open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (context) => page));

  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        /// Players box, with the favorite and poached players under it
        _QuickAccessBox(
          title: '${selectedClub.numberPlayers} Players',
          tooltip: 'Open the Players page',
          onTap: () => open(PlayersPage(
            playerSearchCriterias:
                PlayerSearchCriterias(idClub: [club.id], retired: false),
          )),
          child: FittedBox(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SmallIconButton(
                  icon: iconFavorite,
                  color: Colors.red,
                  tooltip:
                      'Favorite players: ${selectedClub.playersFavorite.length}',
                  onPressed: () => open(const ScoutsPage(
                      initialTab: ScoutsPageTab.followedPlayers)),
                ),
                SmallIconButton(
                  icon: iconPoaching,
                  color: Colors.orange,
                  tooltip:
                      'Poached players: ${selectedClub.playersPoached.length}',
                  onPressed: () => open(const ScoutsPage(
                      initialTab: ScoutsPageTab.poachedPlayers)),
                ),
              ],
            ),
          ),
        ),
        _QuickAccessBox(
          title: 'Transfers',
          tooltip: 'Open the Transfers page',
          onTap: () => open(TransferPage(idClub: club.id)),
          child: const _QuickAccessIcon(iconTransfers),
        ),
        _QuickAccessBox(
          title: 'Games',
          tooltip: 'Open the Games page',
          onTap: () => open(GamesPage(idClub: club.id)),
          child: const _QuickAccessIcon(iconGames),
        ),
        _QuickAccessBox(
          title: 'League',
          tooltip: 'Open the League page',
          onTap: () => open(LeaguePage(
            idLeague: club.idLeague,
            idSelectedClub: selectedClub.id,
          )),
          child: const _QuickAccessIcon(iconLeague),
        ),
      ],
    ),
  );
}

class _QuickAccessIcon extends StatelessWidget {
  final IconData icon;

  const _QuickAccessIcon(this.icon);

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: iconSizeMedium * 0.8,
        child: Icon(icon, size: iconSizeMedium),
      );
}

class _QuickAccessBox extends StatelessWidget {
  final String title;
  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  const _QuickAccessBox({
    required this.title,
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(8);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Tooltip(
          message: tooltip,
          child: InkWell(
            borderRadius: borderRadius,
            onTap: onTap,
            child: Container(
              height: 92,
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: borderRadius,
                border: Border.all(color: Colors.green),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  FittedBox(
                    child:
                        Text(title, style: TextStyle(fontSize: fontSizeSmall)),
                  ),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
