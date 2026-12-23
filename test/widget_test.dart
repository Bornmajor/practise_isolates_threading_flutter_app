import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practise_isolates_threading_flutter_app/experiments/freeze_test_screen.dart';
import 'package:practise_isolates_threading_flutter_app/main.dart';

void main() {
  test('every way of running the work returns the same total', () async {
    expect(heavyWork(1000), 499500);
    expect(await runAsync(1000), 499500);
    expect(await runIsolate(1000), 499500);
  });

  testWidgets('disables the buttons while a task runs', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Freeze test'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Press a button'), findsOneWidget);

    await tester.tap(find.text('Wait'));
    await tester.pump();
    expect(find.text('Wait: running...'), findsOneWidget);
    for (final button in tester.widgetList<ElevatedButton>(
      find.byType(ElevatedButton),
    )) {
      expect(button.enabled, isFalse);
    }

    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.textContaining(RegExp(r'^Wait: \d+ ms$')), findsOneWidget);
    for (final button in tester.widgetList<ElevatedButton>(
      find.byType(ElevatedButton),
    )) {
      expect(button.enabled, isTrue);
    }
  });
}
