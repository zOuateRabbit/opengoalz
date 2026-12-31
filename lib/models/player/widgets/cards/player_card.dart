import 'package:flutter/material.dart';
import 'package:opengoalz/models/club/others/getClubNameWidget.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/stats/playerCardGamesTab.dart';
import 'package:opengoalz/models/player/stats/player_history_timeline.dart';
import 'package:opengoalz/models/player/actions/player_actions_icon_button.dart';
import 'package:opengoalz/models/player/widgets/player_icon.dart';
import 'package:opengoalz/models/player/widgets/tiles/player_contract_duration_tile.dart';
import 'package:opengoalz/models/player/widgets/tiles/player_embodied_tile.dart';
import 'package:opengoalz/models/player/widgets/player_main_information.dart';
import 'package:opengoalz/models/player/widgets/player_shirt_number_icon.dart';
import 'package:opengoalz/models/player/widgets/player_small_notes_icon.dart';
import 'package:opengoalz/models/player/widgets/player_stats_widget.dart';
import 'package:opengoalz/models/playerFavorite/playerFavoriteIconButton.dart';
import 'package:opengoalz/models/playerPoaching/playerPoachingIconButton.dart';
import 'package:opengoalz/provider_user.dart';
import 'package:opengoalz/widgets/small_icon_button.dart';
import 'package:opengoalz/widgets/tab_widget_with_icon.dart';
import 'package:provider/provider.dart';
import 'package:opengoalz/models/player/widgets/player_name_tooltip.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/models/player/pages/players_page.dart';
import 'package:opengoalz/models/player/widgets/embodied_user_icon_button.dart';
import 'package:opengoalz/models/player/widgets/player_status_row.dart';

class PlayerCard extends StatefulWidget {
  final Player player;
  final int?
      index; // Index for displaying in list view. When null, implies only one single player is displayed on the page
  final bool isExpanded; // Whether the card is expanded to show more details
  final bool
      isReturningPlayer; // Whether the player card is for a returning player (e.g., from a search result)

  const PlayerCard({
    super.key,
    required this.player,
    this.index,
    this.isExpanded = false,
    this.isReturningPlayer = false,
  });

  @override
  _PlayerCardState createState() => _PlayerCardState();
}

class _PlayerCardState extends State<PlayerCard> {
  bool _developed = false;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _developed = widget.isExpanded;
  }

  void _handleHoverChange(bool isHovered) {
    setState(() {
      _isHovered = isHovered;
    });
  }

  /// Determines the tap behavior for the player card based on context
  ///
  /// Returns null if no tap action should be available, otherwise returns
  /// a callback that handles navigation based on the card's purpose:
  /// - Returning player: Pops the current screen and returns the selected player
  /// - List item: Navigates to detailed player view
  /// - Single expanded view: No tap action (already viewing details)
  VoidCallback? _getPlayerTapHandler() {
    // Case 1: Returning player scenario (e.g., player selection dialog)
    // User taps to select this player and return it to the previous screen
    if (widget.isReturningPlayer) {
      return () => Navigator.of(context).pop(widget.player);
    }

    // Case 2: Player list item with index (not expanded view)
    // User taps to navigate to detailed player page
    if (widget.index != null) {
      return () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PlayersPage(
              playerSearchCriterias: PlayerSearchCriterias(
                idPlayer: [widget.player.id],
              ),
            ),
          ),
        );
      };
    }

    // Case 3: Single expanded player view (index is null and not returning)
    // No tap action needed as user is already viewing the player details
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<UserSessionProvider>(context, listen: false).user;

    return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
      /// Player Card
      Color playerColor = widget.player.isEmbodiedByCurrentUser
          ? colorIsMine
          : widget.player.isPartOfClubOfCurrentUser
              ? colorIsSelected
              : colorDefault;
      return MouseRegion(
        onEnter: (_) => _handleHoverChange(true),
        onExit: (_) => _handleHoverChange(false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          transform: _isHovered
              ? Matrix4.translationValues(0, -3, 0) // Subtle lift on hover
              : Matrix4.identity(),
          child: InkWell(
            onTap: _getPlayerTapHandler(),
            borderRadius: BorderRadius.circular(12),
            child: Card(
              elevation: _isHovered ? 8.0 : 4.0, // Enhanced shadow on hover

              shape: RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.circular(12), // Adjust border radius as needed
                side: BorderSide(
                  color: _isHovered ? Colors.green : Colors.blueGrey,
                  width: 2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  /// Title of the card
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: playerColor,
                      child: ((widget.index ?? 0) == 0 || _isHovered)
                          ? PlayerIcon(
                              player: widget.player,
                              size: iconSizeLarge,
                            )
                          : Text(
                              (widget.index!).toString(),
                              style: TextStyle(
                                  fontSize: fontSizeMedium,
                                  fontWeight: FontWeight.bold),
                            ),
                    ),
                    contentPadding: const EdgeInsets.only(left: 10, right: 4),
                    horizontalTitleGap: 8,
                    title: Row(
                      children: [
                        Expanded(
                            child: Row(
                          /// On the left side of the card, display the player's name,
                          /// status row, actions, and favorite/poaching icons
                          /// On the right side, display the expand icon button
                          children: [
                            /// Player's name
                            Flexible(
                                child:
                                    PlayerNameTooltip(player: widget.player)),

                            /// If the player is embodied by a user, show the username
                            if (widget.player.userName != null)
                              EmbodiedUserIconButton(
                                userName: widget.player.userName!,
                              ),

                            /// Show the status row of the player
                            PlayerStatusRow(player: widget.player),
                          ],
                        )),

                        /// Player actions widget (list of actions on player)
                        PlayerActionsIconButton(
                          player: widget.player,
                          index: widget.index,
                        ),

                        /// Favorite icon button
                        PlayerFavoriteIconButton(
                            player: widget.player, user: user),

                        /// Poaching icon button
                        PlayerPoachingIconButton(
                            player: widget.player, user: user),

                        /// Expand icon button to show more details
                        SmallIconButton(
                          icon: _developed
                              ? Icons.expand_less
                              : Icons.expand_more,
                          color: Colors.green,
                          tooltip: _developed ? 'Show less' : 'Show more',
                          onPressed: () {
                            setState(() {
                              _developed = !_developed;
                            });
                          },
                        ),
                      ],
                    ),
                    subtitle: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (widget.player.idClub != null)
                          Flexible(
                              child: ClubNameClickable(
                                  idClub: widget.player.idClub!))
                        else
                          Text('No club',
                              style: styleItalicBlueGrey.copyWith(
                                  fontSize: fontSizeSmall)),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            /// Player's shirt number icon
                            PlayerShirtNumberIcon(player: widget.player),

                            /// If the user manages the club or embodies the player
                            if (widget.player.isPartOfClubOfCurrentUser ||
                                widget.player.isEmbodiedByCurrentUser)
                              PlayerSmallNotesIcon(player: widget.player),
                          ],
                        ),
                      ],
                    ),
                  ),

                  /// If not developed, show the main player information
                  if (!_developed)
                    PlayerMainInformation(
                      player: widget.player,
                    ),

                  /// If developed, show the player stats and tabs
                  if (_developed)
                    SizedBox(
                      width: double.infinity,
                      // height: 400, // Adjust the height as needed
                      height: MediaQuery.of(context).size.height -
                          kToolbarHeight -
                          120, // Adjust the height as needed
                      child: DefaultTabController(
                        length: 3,
                        child: Column(children: [
                          TabBar(
                            tabs: [
                              buildTabWithIcon(
                                  icon: iconDetails, text: 'Details'),
                              buildTabWithIcon(
                                  icon: iconTraining, text: 'Stats'),
                              buildTabWithIcon(
                                  icon: Icons.more_horiz, text: 'Others')
                            ],
                          ),
                          Expanded(
                              child: TabBarView(
                            children: [
                              /// Details tab
                              SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    /// Player's main information
                                    PlayerMainInformation(
                                        player: widget.player),

                                    /// ListTile to display only when expended
                                    if (_developed) ...[
                                      if (widget.player.userName != null)

                                        /// Players embodied listtile
                                        PlayerEmbodiedTile(
                                            player: widget.player),

                                      /// Player's end contract list tile
                                      if (widget.player.dateEndContract != null)
                                        PlayerCardContractDurationTile(
                                            player: widget.player),
                                    ]
                                  ],
                                ),
                              ),

                              /// Stats Tab
                              PlayerCardStatsWidget(player: widget.player),

                              PlayerCardOtherTab(widget.player)
                            ],
                          )),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

Widget PlayerCardOtherTab(Player player) {
  return DefaultTabController(
    length: 2,
    child: Column(children: [
      TabBar(
        tabs: [
          buildTabWithIcon(icon: iconGames, text: 'Games'),
          buildTabWithIcon(icon: iconHistory, text: 'History'),
        ],
      ),
      Expanded(
          child: TabBarView(
        children: [
          PlayerGamesTab(player),
          PlayerHistoryTimeline(player: player),
        ],
      )),
    ]),
  );
}
