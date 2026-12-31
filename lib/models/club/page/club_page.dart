import 'package:flutter/material.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/club/class/club_widgets.dart';
import 'package:opengoalz/models/club/class/club_data.dart';
import 'package:opengoalz/models/club/club_service.dart';
import 'package:opengoalz/models/club/others/clubCashListTile.dart';
import 'package:opengoalz/models/club/others/clubHelper.dart';
import 'package:opengoalz/models/multiverse/multiverseWidgets.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/player/pages/players_page.dart';
import 'package:opengoalz/pages/games_page.dart';
import 'package:opengoalz/pages/user_page/user_page.dart';
import 'package:opengoalz/postgresql_requests.dart';
import 'package:opengoalz/provider_theme_app.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/clubHistoryPage.dart';
import 'package:opengoalz/widgets/country_tile.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:opengoalz/widgets/error_with_back_button.dart';
import 'package:provider/provider.dart';
import 'package:opengoalz/models/club/page/edit_coordinates_page.dart';

class ClubPage extends StatefulWidget {
  final int idClub;
  const ClubPage({super.key, required this.idClub});

  static Route<void> route(int idClub) {
    return MaterialPageRoute(
      builder: (context) => ClubPage(idClub: idClub),
    );
  }

  @override
  State<ClubPage> createState() => _ClubPageState();
}

class _ClubPageState extends State<ClubPage> {
  late Stream<Club> _clubStream;

  @override
  void initState() {
    super.initState();
    _clubStream = ClubService().streamClub(widget.idClub,
        Provider.of<UserSessionProvider>(context, listen: false).user);
  }

  Future<void> _showRenameDialog(Club club) async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _RenameClubDialog(name: club.name),
    );
    if (name == null || !mounted) return;
    await operationInDB(context, 'UPDATE', 'clubs',
        data: {'name': name},
        matchCriteria: {'id': club.id},
        messageSuccess: 'Your club is now called $name');
  }

  void _showEditCoordinatesDialog(BuildContext context, Club club) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EditCoordinatesPage(club: club),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Club>(
      stream: _clubStream,
      builder: (context, AsyncSnapshot<Club> snapshot) {
        if (snapshot.hasError) {
          return ErrorWithBackButton(errorMessage: snapshot.error.toString());
        } else if (!snapshot.hasData) {
          return loadingCircularAndText('Loading club');
        } else {
          Club club = snapshot.data!;
          return Scaffold(
            appBar: AppBar(
              title: getClubName(context, club),
              leading: goBackIconButton(context),
            ),
            body: MaxWidthContainer(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        iconClub,
                        size: iconSizeLarge,
                        color: getClubColor(club),
                      ),
                      title: Text(
                        club.name,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: fontSizeLarge,
                        ),
                      ),
                      subtitle: Text(
                        'Created on ${formatDay(club.createdAt)}',
                        style: styleItalicBlueGrey.copyWith(
                            fontSize: fontSizeSmall),
                      ),
                      trailing: club.isBelongingToConnectedUser
                          ? IconButton(
                              tooltip: 'Change the club name',
                              icon: Icon(Icons.edit,
                                  size: iconSizeSmall, color: Colors.green),
                              onPressed: () => _showRenameDialog(club),
                            )
                          : null,
                      shape: shapePersoRoundedBorder(),
                    ),

                    /// Last results
                    ListTile(
                      leading: Icon(iconGames,
                          size: iconSizeMedium, color: Colors.green),
                      title: Text('Last results',
                          style: TextStyle(fontSize: fontSizeMedium)),
                      trailing: getLastResultsWidget(context, club),
                      shape: shapePersoRoundedBorder(),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => GamesPage(idClub: club.id)),
                      ),
                    ),

                    /// History
                    ListTile(
                      leading: Icon(iconHistory,
                          size: iconSizeMedium, color: Colors.green),
                      title: Text('Club history',
                          style: TextStyle(fontSize: fontSizeMedium)),
                      shape: shapePersoRoundedBorder(),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => ClubHistoryPage(club: club)),
                      ),
                    ),

                    /// Username of the club owner
                    ListTile(
                        shape: shapePersoRoundedBorder(),
                        title: getUserName(context, userName: club.userName),
                        subtitle: Text(
                            club.userSince == null
                                ? 'No human manager, invite a friend!'
                                : 'Manager since ${formatDay(club.userSince!)}',
                            style: styleItalicBlueGrey.copyWith(
                                fontSize: fontSizeSmall)),
                        onTap: club.userSince == null
                            ? null
                            : () async {
                                /// Reset the user to the user that is being visited
                                final bool isLoaded =
                                    await Provider.of<UserSessionProvider>(
                                            context,
                                            listen: false)
                                        .tryFetchUser(context,
                                            userName: club.userName);
                                if (!isLoaded || !context.mounted) return;

                                /// Modify the app theme if the user is not the connected user
                                Provider.of<ThemeProvider>(context,
                                        listen: false)
                                    .setOtherThemeWhenSelectedUserIsNotConnectedUser(
                                        Provider.of<UserSessionProvider>(
                                                context,
                                                listen: false)
                                            .user
                                            .isConnectedUser);

                                /// Go to the User's Page
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => UserPage(
                                        // userName: club.userName,
                                        ),
                                  ),
                                );
                              }),

                    /// Multiverse
                    getMultiverseListTileFromId(context, club.idMultiverse),

                    /// Players
                    ListTile(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PlayersPage(
                              playerSearchCriterias: PlayerSearchCriterias(
                                  idClub: [club.id], retired: false),
                            ),
                          ),
                        );
                      },
                      shape: shapePersoRoundedBorder(),
                      leading: Icon(
                        Icons.people,
                        size: iconSizeMedium,
                        color: Colors.green,
                      ), // Icon to indicate players
                      title: Text(
                        'Number of players: ${club.numberPlayers}',
                        style: TextStyle(fontSize: fontSizeMedium),
                      ),
                    ),

                    /// Fans
                    ListTile(
                      onTap: () async {
                        ClubData.showClubDataHistoryChartDialog(
                          context,
                          club.id,
                          'number_fans',
                          'Number of fans',
                        );
                      },
                      shape: shapePersoRoundedBorder(),
                      leading: Icon(
                        iconFans,
                        size: iconSizeMedium,
                        color: Colors.green,
                      ), // Icon to indicate players
                      title: Text(
                        club.clubData.numberFans.toString(),
                        style: TextStyle(
                            fontSize: fontSizeMedium,
                            fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        'Size of the club fan base',
                        style: styleItalicBlueGrey.copyWith(
                            fontSize: fontSizeSmall),
                      ),
                    ),

                    /// League
                    clubLeagueAndRankingListTile(context, club),

                    /// Country
                    CountryTileFromId(
                      idCountry: club.idCountry,
                      idMultiverse: club.idMultiverse,
                    ),

                    /// GPS Coordinates
                    ListTile(
                      leading: Icon(
                        Icons.location_on,
                        size: iconSizeMedium,
                        color: Colors.blue,
                      ),
                      title: Text(
                        'GPS Coordinates',
                        style: TextStyle(fontSize: fontSizeMedium),
                      ),
                      subtitle: Text(
                        club.formattedCoordinates ?? 'Not set',
                        style: TextStyle(fontSize: fontSizeSmall),
                      ),
                      trailing: club.isBelongingToConnectedUser
                          ? IconButton(
                              icon: Icon(Icons.edit, size: iconSizeSmall),
                              onPressed: () =>
                                  _showEditCoordinatesDialog(context, club),
                            )
                          : null,
                      shape: shapePersoRoundedBorder(),
                      onTap: club.isBelongingToConnectedUser
                          ? () => _showEditCoordinatesDialog(context, club)
                          : null,
                    ),

                    /// Finances
                    getClubCashListTile(context, club),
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

/// Asks for a new name, returns null when nothing changes
class _RenameClubDialog extends StatefulWidget {
  const _RenameClubDialog({required this.name});

  final String name;

  @override
  State<_RenameClubDialog> createState() => _RenameClubDialogState();
}

class _RenameClubDialogState extends State<_RenameClubDialog> {
  late final _controller = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isValid {
    final name = _controller.text.trim();
    return name.isNotEmpty && name != widget.name;
  }

  void _submit() {
    if (_isValid) Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change the club name'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _submit(),
        decoration: const InputDecoration(labelText: 'New name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: persoCancelRow(),
        ),
        TextButton(
          onPressed: _isValid ? _submit : null,
          child: persoValidRow('Change'),
        ),
      ],
    );
  }
}
