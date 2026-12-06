import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:guildhall/main.dart';
import 'package:guildhall/models/dungeon.dart';

const _testDungeons = [
  Dungeon(id: 'deadmines', name: 'The Deadmines', zone: 'Westfall', minLevel: 17, maxLevel: 26),
  Dungeon(id: 'wailing-caverns', name: 'Wailing Caverns', zone: 'The Barrens', minLevel: 15, maxLevel: 24),
  Dungeon(id: 'shadowfang-keep', name: 'Shadowfang Keep', zone: 'Silverpine Forest', minLevel: 20, maxLevel: 30),
];

Future<void> _startApp(WidgetTester tester) async {
  await tester.pumpWidget(const GuildhallApp(initialDungeons: _testDungeons));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('starts on the board and switches to the roster tab',
      (tester) async {
    await _startApp(tester);

    expect(find.text('Dungeon Board'), findsOneWidget);
    expect(find.text('The Deadmines'), findsOneWidget);

    await tester.tap(find.text('Roster'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Guild Roster'), findsOneWidget);
  });

  testWidgets('character form rejects a single name and an invalid level',
      (tester) async {
    await _startApp(tester);
    await tester.tap(find.text('Roster'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add character'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Character name'), 'Testy');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Level (1–60)'), '75');
    await tester.ensureVisible(find.text('Add to roster'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to roster'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a first and last name, each 2–12 letters'),
        findsOneWidget);
    expect(find.text('Level must be between 1 and 60'), findsOneWidget);
    expect(find.text('Pick at least one role'), findsOneWidget);
  });

  testWidgets('post form shows errors when submitted empty', (tester) async {
    await _startApp(tester);
    await tester.tap(find.text('New run'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Post run'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Post run'));
    await tester.pumpAndSettle();

    expect(find.text('Choose a dungeon'), findsOneWidget);
    expect(find.text('Choose who is organizing'), findsOneWidget);
    expect(find.text('Pick a date and a time'), findsOneWidget);
  });

  testWidgets('tablet landscape shows the run list and details side by side',
      (tester) async {
    // Pixel Tablet in landscape: 1280 x 800 logical pixels.
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _startApp(tester);

    // The first run opens in the right-hand pane without any tap:
    // its name shows on the card and in the pane's app bar.
    expect(find.text('The Deadmines'), findsNWidgets(2));
    expect(find.textContaining('PARTY ('), findsOneWidget);

    // Tapping another card swaps the pane instead of opening a new screen.
    await tester.tap(find.text('Wailing Caverns'));
    await tester.pumpAndSettle();
    expect(find.text('Wailing Caverns'), findsNWidgets(2));
    expect(find.text('The Deadmines'), findsOneWidget);
    expect(find.text('Dungeon Board'), findsOneWidget);
  });
}
