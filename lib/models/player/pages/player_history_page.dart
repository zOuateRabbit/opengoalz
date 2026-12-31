import 'package:flutter/material.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/stats/player_history_timeline.dart';
import 'package:opengoalz/models/player/widgets/player_name_tooltip.dart';
import 'package:opengoalz/widgets/page_title.dart';

class PlayerHistoryPage extends StatelessWidget {
  final Player player;

  const PlayerHistoryPage({super.key, required this.player});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: PageTitle('Player history',
              about: PlayerNameTooltip(player: player))),
      body: PlayerHistoryTimeline(
        player: player,
      ),
    );
  }
}
