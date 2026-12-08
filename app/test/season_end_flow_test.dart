import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goat_app/bridge/mock_bridge.dart';
import 'package:goat_app/career_theme.dart';
import 'package:goat_app/screens/season_end_screen.dart';
import 'package:goat_app/state/game_controller.dart';

void main() {
  testWidgets(
    'Season review shows awards, rankings and transfer decisions before next season',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final bridge = MockBridge();
      await bridge.newGame('Alex', 0, 0, 42, 1);
      for (var week = 0; week < 200; week++) {
        final snapshot = await bridge.advanceWeek();
        if (snapshot.season_complete) break;
        if (snapshot.week_training_done && snapshot.week_fixtures.isNotEmpty) {
          await bridge.playRound(false);
        }
      }
      final container = ProviderContainer(
        overrides: [bridgeProvider.overrideWithValue(bridge)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: careerTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SeasonEndScreen()),
                  ),
                  child: const Text('Review'),
                ),
              ),
            ),
          ),
        ),
      );
      Future<void> press(String label) async {
        final target = find.text(label).hitTestable();
        await tester.scrollUntilVisible(
          target,
          220,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      await press('Settle the season');
      expect(find.text('Player of the Year'), findsOneWidget);
      await press('How the schools see it');
      expect(find.text('The Statisticians'), findsOneWidget);
      await press('Contract and transfer');
      expect(find.text('Accept'), findsWidgets);
      await press('Stay put');
      await press('Onward');
      await press('Start next season');
      expect(find.text('Review'), findsOneWidget);
      expect(container.read(gameControllerProvider).snapshot?.season_number, 2);
    },
  );
}
