import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/models/game/class/game.dart';
import 'package:opengoalz/models/game/scoreWidget.dart';

/// Shows the score of a finished game, with only what the score needs
Future<void> pumpScore(WidgetTester tester, int? left, int? right) {
  final game = Game.fromMap({
    'id': 42,
    'is_playing': false,
    'is_left_forfeit': false,
    'is_right_forfeit': false,
    'date_start': '2026-12-30T12:00:00Z',
    'week_number': 1,
    'id_multiverse': 1,
    'season_number': 1,
    'id_games_description': 1,
    'score_left': left,
    'score_right': right,
  }, null);
  return tester.pumpWidget(ScreenUtilInit(
    builder: (context, child) => MaterialApp(
      home: Scaffold(body: Builder(builder: (_) => getScoreRowFromGame(game))),
    ),
  ));
}

void main() {
  testWidgets('missing left score', (tester) async {
    await pumpScore(tester, null, 2);
    expect(
        find.text('ERROR: Unknown left score of the game 42'), findsOneWidget);
  });

  testWidgets('missing right score', (tester) async {
    await pumpScore(tester, 1, null);
    expect(
        find.text('ERROR: Unknown right score of the game 42'), findsOneWidget);
  });

  testWidgets('both scores', (tester) async {
    await pumpScore(tester, 3, 2);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });
}
