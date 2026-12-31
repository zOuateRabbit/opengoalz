import 'package:flutter/material.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/club/class/club.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/teamcomp/teamCompMainTab.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/goBack_tool_tip.dart';
import 'package:opengoalz/widgets/max_width_widget.dart';
import 'package:opengoalz/widgets/tab_widget_with_icon.dart';
import 'package:provider/provider.dart';
import 'package:opengoalz/models/teamcomp/teamcomp_service.dart';

class TeamCompsPage extends StatefulWidget {
  final int idClub;
  final int seasonNumber;
  const TeamCompsPage(
      {super.key, required this.idClub, required this.seasonNumber});

  static Route<void> route(int idClub, int seasonNumber) {
    return MaterialPageRoute(
      builder: (context) => TeamCompsPage(
        idClub: idClub,
        seasonNumber: seasonNumber,
      ),
    );
  }

  @override
  State<StatefulWidget> createState() {
    return _TeamCompsPageState();
  }
}

class _TeamCompsPageState extends State<TeamCompsPage> {
  late Stream<Club> _clubStream;
  late int _seasonNumber;

  @override
  void initState() {
    super.initState();

    _seasonNumber = widget.seasonNumber; // Initialize _seasonNumber here
    _loadClubStream();
  }

  void _loadClubStream() {
    _clubStream = TeamCompService().streamTeamComps(
        widget.idClub,
        _seasonNumber,
        Provider.of<UserSessionProvider>(context, listen: false).user);
  }

  @override
  Widget build(BuildContext context) {
    Profile currentUser = Provider.of<UserSessionProvider>(context).user;
    return StreamBuilder<Club>(
        stream: _clubStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return loadingCircularAndText('Loading teamcomps...');
          } else if (snapshot.hasError) {
            return Center(
              child: Text('ERROR: ${snapshot.error}'),
            );
          } else if (!snapshot.hasData || snapshot.data == null) {
            return const Center(
              child: Text('No data available'),
            );
          } else {
            Club club = snapshot.data!;
            return Scaffold(
              appBar: AppBar(
                // title: Text('TeamComps for season ${_seasonNumber}',
                title: Text('TeamComps',
                    style: TextStyle(fontSize: fontSizeLarge)),
                leading: goBackIconButton(context),
                actions: [
                  if (_seasonNumber > 1)
                    IconButton(
                      tooltip: 'Previous season',
                      onPressed: () {
                        setState(() {
                          _seasonNumber -= 1;
                          _loadClubStream();
                        });
                      },
                      icon: Icon(Icons.arrow_circle_left,
                          size: iconSizeLarge, color: Colors.green),
                    ),
                  IconButton(
                    tooltip: 'Next season',
                    onPressed: () {
                      setState(() {
                        _seasonNumber += 1;
                        _loadClubStream();
                      });
                    },
                    icon: Icon(Icons.arrow_circle_right,
                        size: iconSizeLarge, color: Colors.green),
                  ),
                ],
              ), //Row presentation of the game

              body: MaxWidthContainer(
                child: DefaultTabController(
                  length: 2, // Number of tabs for the outer TabController
                  child: Column(
                    children: [
                      TabBar(
                        tabs: [
                          buildTabWithIcon(icon: Icons.save, text: 'Defaults'),
                          buildTabWithIcon(
                              icon: iconGames, text: 'Season $_seasonNumber'),
                        ],
                      ),
                      Expanded(
                        child: TabBarView(
                          children: [
                            /// Default teamcomps
                            club.defaultTeamComps.isEmpty
                                ? Center(
                                    child:
                                        Text('No default teamcomps found...'))
                                : DefaultTabController(
                                    length: club.defaultTeamComps
                                        .length, // Number of tabs for the outer TabController
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        TabBar(
                                          isScrollable: true,
                                          tabs: [
                                            ...List<Widget>.generate(
                                              club.defaultTeamComps.length,
                                              (index) => buildTabWithIcon(
                                                icon: Icons.save,
                                                iconColor:
                                                    club.defaultTeamComps[index]
                                                                .errors ==
                                                            null
                                                        ? Colors.green
                                                        : Colors.red,
                                                text: club
                                                    .defaultTeamComps[index]
                                                    .name,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Expanded(
                                          child: TabBarView(
                                            children: List<Widget>.generate(
                                                club.defaultTeamComps.length,
                                                (index) => TeamCompMainTab(
                                                    context,
                                                    currentUser,
                                                    club.defaultTeamComps[
                                                        index])),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                            /// Season teamcomps
                            club.teamComps.isEmpty
                                ? Center(
                                    child: Text(
                                      'No teamcomps found for season $_seasonNumber...',
                                      style:
                                          TextStyle(fontSize: fontSizeMedium),
                                    ),
                                  )
                                : DefaultTabController(
                                    length: club.teamComps
                                        .length, // Number of tabs for the outer TabController
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        TabBar(
                                          isScrollable: true,
                                          tabs: List<Widget>.generate(
                                            club.teamComps.length,
                                            (index) => Tab(
                                              child: Text(
                                                (index + 1).toString(),
                                                style: TextStyle(
                                                    color:
                                                        // If played, show default color, if error == null show green, else show red
                                                        club.teamComps[index]
                                                                .isPlayed
                                                            ? null
                                                            : club.teamComps[index]
                                                                        .errors ==
                                                                    null
                                                                ? Colors.green
                                                                : Colors.red),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: TabBarView(
                                            children: List<Widget>.generate(
                                                14,
                                                (index) => TeamCompMainTab(
                                                    context,
                                                    currentUser,
                                                    club.teamComps[index])),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              ),
            );
          }
        });
  }
}
