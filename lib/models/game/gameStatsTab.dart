import 'package:flutter/material.dart';
import 'package:opengoalz/widgets/live_builder.dart';
import 'package:opengoalz/constants.dart';
import 'package:opengoalz/functions/loadingCircularAndText.dart';
import 'package:opengoalz/models/game/class/game.dart';
import 'package:opengoalz/models/gameWeights.dart';
import 'package:opengoalz/widgets/graph_widget.dart';
import 'package:opengoalz/widgets/error_with_back_button.dart';

import '../club/class/club.dart';
import '../club/class/club_widgets.dart';

Widget gameStatsWidget(Game game) {
  return LiveBuilder(
    id: game.id,
    open: () => fetchGameStats(game.id).asStream(),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return loadingCircularAndText('Loading game stats');
      } else if (snapshot.hasError) {
        return ErrorWithBackButton(errorMessage: snapshot.error.toString());
      } else if (!snapshot.hasData) {
        return const SizedBox.shrink();
      } else {
        final List<GameStat> gameStats = snapshot.data as List<GameStat>;
        if (gameStats.isEmpty) {
          return Center(
            child: Text('No statistics for this game',
                style: TextStyle(fontSize: fontSizeMedium)),
          );
        }
        Widget clubName(Club club) =>
            Expanded(flex: 2, child: getClubNameClickable(context, club));

        return ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Average strength of the teams during the game, tap a line to see it minute by minute',
                style: styleItalicBlueGrey.copyWith(fontSize: fontSizeSmall),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const Expanded(flex: 2, child: SizedBox()),
                  clubName(game.leftClub),
                  formSpacer6,
                  clubName(game.rightClub),
                ],
              ),
            ),
            _buildDataRow(
                context,
                game,
                'Left Defense',
                gameStats,
                (stat) => stat.weightsLeft.leftDefense,
                (stat) => stat.weightsRight.leftDefense),
            _buildDataRow(
                context,
                game,
                'Central Defense',
                gameStats,
                (stat) => stat.weightsLeft.centralDefense,
                (stat) => stat.weightsRight.centralDefense),
            _buildDataRow(
                context,
                game,
                'Right Defense',
                gameStats,
                (stat) => stat.weightsLeft.rightDefense,
                (stat) => stat.weightsRight.rightDefense),
            _buildDataRow(
                context,
                game,
                'Midfield',
                gameStats,
                (stat) => stat.weightsLeft.midfield,
                (stat) => stat.weightsRight.midfield),
            _buildDataRow(
                context,
                game,
                'Left Attack',
                gameStats,
                (stat) => stat.weightsLeft.leftAttack,
                (stat) => stat.weightsRight.leftAttack),
            _buildDataRow(
                context,
                game,
                'Central Attack',
                gameStats,
                (stat) => stat.weightsLeft.centralAttack,
                (stat) => stat.weightsRight.centralAttack),
            _buildDataRow(
                context,
                game,
                'Right Attack',
                gameStats,
                (stat) => stat.weightsLeft.rightAttack,
                (stat) => stat.weightsRight.rightAttack),
          ],
        );
      }
    },
  );
}

Widget _buildDataRow(
    BuildContext context,
    Game game,
    String title,
    List<GameStat> gameStats,
    double Function(GameStat) leftValue,
    double Function(GameStat) rightValue) {
  final left = gameStats.map(leftValue).toList();
  final right = gameStats.map(rightValue).toList();

  Widget average(List<double> values, Color color) => Expanded(
        flex: 2,
        child: Text(
          (values.reduce((a, b) => a + b) / values.length).toStringAsFixed(1),
          style: TextStyle(
              fontSize: fontSizeMedium,
              fontWeight: FontWeight.bold,
              color: color),
        ),
      );

  return ListTile(
    dense: true,
    title: Row(
      children: [
        Expanded(
            flex: 2,
            child: Text(title, style: TextStyle(fontSize: fontSizeMedium))),
        average(left, Colors.blue),
        formSpacer6,
        average(right, Colors.red),
      ],
    ),
    onTap: () => showDialog(
      context: context,
      builder: (context) => ChartDialogBox(
        chartData: ChartData(
          title: title,
          yValues: [left, right],
          labels: [game.leftClub.name, game.rightClub.name],
          typeXAxis: XAxisType.gameMinute,
        ),
      ),
    ),
  );
}

class GameStat {
  final int id;
  final DateTime createdAt;
  final int? idGame;
  final int period;
  final int minute;
  final GameWeights weightsLeft;
  final GameWeights weightsRight;

  GameStat({
    required this.id,
    required this.createdAt,
    this.idGame,
    required this.period,
    required this.minute,
    required this.weightsLeft,
    required this.weightsRight,
  });

  factory GameStat.fromJson(Map<String, dynamic> json) {
    return GameStat(
      id: json['id'],
      createdAt: DateTime.parse(json['created_at']),
      idGame: json['id_game'],
      period: json['period'],
      minute: json['minute'],
      weightsLeft: GameWeights.fromList(json['weights_left']),
      weightsRight: GameWeights.fromList(json['weights_right']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'created_at': createdAt.toIso8601String(),
      'id_game': idGame,
      'period': period,
      'minute': minute,
      'weights_left': weightsLeft,
      'weights_right': weightsRight,
    };
  }
}

Future<List<GameStat>> fetchGameStats(int idGame) async {
  final response = await supabase
      .from('game_stats')
      .select()
      .eq('id_game', idGame)
      .order('period', ascending: true)
      .order('minute', ascending: true);

  return List<GameStat>.from(response.map((json) => GameStat.fromJson(json)));
}
