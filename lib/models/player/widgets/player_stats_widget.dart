import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_radar_chart/flutter_radar_chart.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/models/player/class/player.dart';
import 'package:opengoalz/models/player/dialogs/playerTrainingCoefDialogBox.dart';
import 'package:opengoalz/models/player/widgets/tiles/player_user_points_tile.dart';
import 'package:opengoalz/models/player/widgets/player_stat_linear_widget.dart';
import 'package:opengoalz/widgets/tab_widget_with_icon.dart';

class PlayerCardStatsWidget extends StatefulWidget {
  final Player player;

  const PlayerCardStatsWidget({super.key, required this.player});

  @override
  _PlayerCardStatsWidgetState createState() => _PlayerCardStatsWidgetState();
}

class _PlayerCardStatsWidgetState extends State<PlayerCardStatsWidget> {
  int _playerHistoricStatsLength = 0; // Initialize with default value
  int _weekOffsetToCompareWithNow = 0; // Initialize with default value
  List<Map> listPlayerHistoricStats = [];
  bool _showTrainingCoef = true;

  @override
  void initState() {
    super.initState();

    _loadHistoricStats();
  }

  Future<void> _loadHistoricStats() async {
    try {
      final data = await supabase
          .from('players_history_stats')
          .select()
          .eq('id_player', widget.player.id)
          .order('created_at', ascending: true);
      if (!mounted) return;
      setState(() {
        listPlayerHistoricStats = data;
        _playerHistoricStatsLength = listPlayerHistoricStats.length;
        _weekOffsetToCompareWithNow =
            max(0, min(15, _playerHistoricStatsLength) - 1);
      });
    } catch (error) {
      debugPrint('History of stats: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(
            tabs: [
              buildTabWithIcon(icon: iconHistory, text: 'Main Stats'),
              buildTabWithIcon(icon: Icons.query_stats, text: 'Other Stats'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                WidgetMainStats(),
                WidgetOtherStats(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget WidgetMainStats() {
    final statsNow = [
      widget.player.keeper,
      widget.player.defense,
      widget.player.passes,
      widget.player.playmaking,
      widget.player.winger,
      widget.player.scoring,
      widget.player.freekick,
    ];
    var statsHistoric = [];
    if (listPlayerHistoricStats.isNotEmpty && _weekOffsetToCompareWithNow > 0) {
      int index = listPlayerHistoricStats.length - _weekOffsetToCompareWithNow;
      statsHistoric = [
        listPlayerHistoricStats[index]['keeper'],
        listPlayerHistoricStats[index]['defense'],
        listPlayerHistoricStats[index]['passes'],
        listPlayerHistoricStats[index]['playmaking'],
        listPlayerHistoricStats[index]['winger'],
        listPlayerHistoricStats[index]['scoring'],
        listPlayerHistoricStats[index]['freekick'],
      ];
    }

    final maxStat = widget.player.trainingCoef.reduce(max);
    final List<double> statsTrainingCoef = widget.player.trainingCoef
        .map((coef) => 100 * coef / maxStat.toDouble())
        .toList();
    return SingleChildScrollView(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: double.infinity,
            height: 240, // Adjust the height as needed
            child: RadarChart(
              ticks: const [25, 50, 75, 100],
              features: const [
                'Goalkeeping',
                'Defending',
                'Passing',
                'Playmaking',
                'Winger',
                'Scoring',
                'Free kick',
              ],
              data: [
                statsNow,
                if (statsHistoric.isNotEmpty) statsHistoric.cast<num>(),
                if (_showTrainingCoef) statsTrainingCoef
              ],
              // Readable on both themes
              featuresTextStyle: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: fontSizeSmall),
              ticksTextStyle:
                  const TextStyle(color: Colors.blueGrey, fontSize: 10),
              outlineColor: Colors.blueGrey,
              axisColor: Colors.blueGrey,
              graphColors: const [Colors.green, Colors.orange, Colors.blue],
            ),
          ),

          /// Training coef
          ListTile(
            leading: Icon(
              iconStats,
              size: iconSizeMedium,
              color: Colors.green,
            ),
            title: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Points gained this season: ',
                    style: TextStyle(fontSize: fontSizeMedium)),
                Text(widget.player.trainingPointsUsed.floor().toString(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: widget.player.trainingPointsUsed < 0
                          ? Colors.red
                          : Colors.green,
                      fontSize: fontSizeMedium,
                    )),
              ],
            ),
            subtitle: Text(
              'Progression is based on the training coef and the staff',
              style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall),
            ),

            /// Only the manager of the club can change the training
            onTap: !widget.player.isPartOfClubOfCurrentUser
                ? null
                : () {
                    showDialog(
                      context: context,
                      builder: (BuildContext context) {
                        return PlayerTrainingDialog(player: widget.player);
                      },
                    );
                  },
            shape: shapePersoRoundedBorder(
              Colors.green,
              2,
            ),
            trailing: Tooltip(
              message: 'Show/Hide Training Coef',
              child: Switch(
                value: _showTrainingCoef,
                onChanged: (value) {
                  setState(() {
                    _showTrainingCoef = value;
                  });
                },
              ),
            ),
          ),

          /// Display available user points if the player is embodied by a user
          if (widget.player.isEmbodiedByCurrentUser)
            PlayerUserPointsTile(player: widget.player),

          /// Compare with a specific week to check progress
          moveHistoricDataListTile(),
        ],
      ),
    );
  }

  Widget WidgetOtherStats() {
    final stats = [
      'Motivation',
      'Form',
      'Stamina',
      'Energy',
      'Experience',
      'Loyalty',
      'Leadership',
      'Discipline',
      'Communication',
      'Aggressivity',
      'Composure',
      'Teamwork',
    ];

    return SingleChildScrollView(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          moveHistoricDataListTile(),
          ListTile(
            leading: Icon(
              Icons.height,
              size: iconSizeMedium,
              color: Colors.green,
            ),
            title: Text(widget.player.size.toString(),
                style: TextStyle(fontSize: fontSizeMedium)),
            subtitle: Text(
              'Player\'s size (in cm)',
              style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall),
            ),
            shape: shapePersoRoundedBorder(),
          ),
          for (var stat in stats)
            PlayerStatLinearTile(
              /// Player instance
              player: widget.player,

              /// Stat label
              label: stat,

              /// List of stats history
              statsHistoryAll: [
                if (listPlayerHistoricStats.isNotEmpty)
                  ...listPlayerHistoricStats
                      .map((s) => s[stat.toLowerCase()].toDouble()),
                widget.player.toJson()[stat.toLowerCase()]
              ],

              /// Week offset to compare with now
              weekOffsetToCompareWithNow: _weekOffsetToCompareWithNow,
            ),
        ],
      ),
    );
  }

  /// Compares with another week, null when there is none in this direction
  VoidCallback? _compareOffset(int change) {
    final int newOffset = (_weekOffsetToCompareWithNow + change)
        .clamp(0, max(0, _playerHistoricStatsLength - 1));
    if (newOffset == _weekOffsetToCompareWithNow) return null;
    return () => setState(() => _weekOffsetToCompareWithNow = newOffset);
  }

  Widget moveHistoricDataListTile() {
    return ListTile(
      leading: Icon(
        iconHistory,
        size: iconSizeMedium,
        color: Colors.green,
      ),
      title: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Text(
            _playerHistoricStatsLength > 0
                ? 'Player Stats History'
                : 'No Stats History',
            style: TextStyle(fontSize: fontSizeMedium),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Previous 14 weeks',
                icon: Icon(Icons.keyboard_double_arrow_left),
                onPressed: _compareOffset(14),
              ),
              IconButton(
                tooltip: 'Previous week',
                icon: Icon(Icons.keyboard_arrow_left),
                onPressed: _compareOffset(1),
              ),
              IconButton(
                tooltip: 'Next week',
                icon: Icon(Icons.keyboard_arrow_right),
                onPressed: _compareOffset(-1),
              ),
              IconButton(
                tooltip: 'Next 14 weeks',
                icon: Icon(Icons.keyboard_double_arrow_right),
                onPressed: _compareOffset(-14),
              ),
            ],
          ),
        ],
      ),
      subtitle: Text(
        _weekOffsetToCompareWithNow == 0
            ? 'No comparison'
            : _weekOffsetToCompareWithNow == 1
                ? 'Compare with last week'
                : 'Compare with $_weekOffsetToCompareWithNow weeks ago',
        style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall),
      ),
      shape: shapePersoRoundedBorder(),
    );
  }
}
