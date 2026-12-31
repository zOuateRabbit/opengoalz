import 'package:flutter/material.dart';
import 'package:opengoalz/models/player/pages/players_page.dart';
import 'package:opengoalz/models/player/widgets/cards/player_card.dart';
import 'package:opengoalz/models/playerSearchCriterias.dart';
import 'package:opengoalz/models/profile.dart';
import 'package:opengoalz/pages/user_page/user_page_add_player_tile.dart';

class UserPagePlayersTab extends StatelessWidget {
  final Profile user;

  const UserPagePlayersTab({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final players = user.playersIncarnated;
    final isAlone = players.length == 1;

    return ListView(
      children: [
        if (user.isConnectedUser) UserPageAddPlayerTile(user: user),
        for (final (index, player) in players.indexed)
          InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PlayersPage(
                  playerSearchCriterias:
                      PlayerSearchCriterias(idPlayer: [player.id]),
                ),
              ),
            ),
            child: PlayerCard(
              player: player,
              index: isAlone ? 0 : index + 1,
              isExpanded: isAlone,
            ),
          ),
      ],
    );
  }
}
