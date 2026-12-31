import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/models/subs.dart';
import 'package:opengoalz/models/teamcomp/substitutionOrderDialog.dart';

/// Opens the window; what it returns is added to the list
Future<List<SubstitutionOrder?>> openDialog(WidgetTester tester) async {
  final results = <SubstitutionOrder?>[];
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => TextButton(
        onPressed: () async => results.add(await showDialog<SubstitutionOrder>(
          context: context,
          builder: (_) => const SubstitutionOrderDialog(
            playerOutName: 'Ann Out',
            bench: {15: 'Bob Bench', 16: 'Cid Bench'},
          ),
        )),
        child: const Text('open'),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

Future<void> choose(WidgetTester tester, String field, String choice) async {
  await tester.tap(find.text(field));
  await tester.pumpAndSettle();
  await tester.tap(find.text(choice).last);
  await tester.pumpAndSettle();
}

void main() {
  test('describes the score an order waits for', () {
    expect(GameSub.describeCondition(null), 'Whatever the score');
    expect(GameSub.describeCondition(0), 'Drawing');
    expect(GameSub.describeCondition(1), 'Winning by 1 or more');
    expect(GameSub.describeCondition(-2), 'Losing by 2 or more');
  });

  testWidgets('returns the order', (tester) async {
    final results = await openDialog(tester);
    await choose(tester, 'By', 'Cid Bench');
    await tester.enterText(find.byType(TextFormField), '75');
    await choose(tester, 'Whatever the score', 'Losing by 1 or more');
    await tester.tap(find.text('Save the order'));
    await tester.pumpAndSettle();
    expect(results, [(idPlayerIn: 16, minute: 75, condition: -1)]);
  });

  testWidgets('needs a player and a minute of the game', (tester) async {
    final results = await openDialog(tester);
    await tester.enterText(find.byType(TextFormField), '121');
    await tester.tap(find.text('Save the order'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a player of the bench'), findsOneWidget);
    expect(find.text('A minute from 1 to 120'), findsOneWidget);
    expect(results, isEmpty);
  });

  testWidgets('Cancel saves nothing', (tester) async {
    final results = await openDialog(tester);
    await choose(tester, 'By', 'Bob Bench');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(results, [null]);
  });
}
