import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practise_isolates_threading_flutter_app/experiments/json_parsing_screen.dart';
import 'package:practise_isolates_threading_flutter_app/main.dart';

void main() {
  test('both ways of parsing return the same items', () async {
    final text = makeJson(3);
    final direct = parseDirect(text);

    expect(direct, hasLength(3));
    expect(direct.last['name'], 'User 2');
    expect(await parseInIsolate(text), direct);
    expect(await makeJsonInIsolate(3), text);
  });

  testWidgets('each button parses its JSON and shows the result', (
    tester,
  ) async {
    // Isolates need real time, which widget tests only allow in runAsync.
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(finder, findsOneWidget);
    }

    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('JSON parsing'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await waitFor(find.text('Press a button'));

    for (final (name, count) in [
      ('Small direct', 10),
      ('Small isolate', 10),
      ('Large direct', 300000),
      ('Large isolate', 300000),
    ]) {
      await tester.tap(find.widgetWithText(ElevatedButton, name));
      await tester.pump();
      await waitFor(find.textContaining('$name: $count items'));
    }
  });
}
