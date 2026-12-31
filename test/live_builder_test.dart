import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opengoalz/widgets/live_builder.dart';

void main() {
  testWidgets('opens the stream once per id, and closes it', (tester) async {
    int opened = 0;
    int closed = 0;
    Widget widget(int id) => LiveBuilder<int>(
          id: id,
          open: () {
            opened++;
            return StreamController<int>(onCancel: () => closed++).stream;
          },
          builder: (context, snapshot) => const SizedBox(),
        );

    await tester.pumpWidget(widget(1));
    await tester.pumpWidget(widget(1));
    expect((opened, closed), (1, 0));
    await tester.pumpWidget(widget(2));
    expect((opened, closed), (2, 1));
    await tester.pumpWidget(const SizedBox());
    expect((opened, closed), (2, 2));
  });
}
