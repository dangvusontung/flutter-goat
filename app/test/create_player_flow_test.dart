import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goat_app/bridge/mock_bridge.dart';
import 'package:goat_app/main.dart';
import 'package:goat_app/screens/home_shell.dart';
import 'package:goat_app/state/game_controller.dart';

/// Regression test for the "stuck in create player" bug: read-only bridge
/// calls are issued from FutureBuilders during build, and used to toggle the
/// controller's `busy` flag — the resulting rebuild re-issued the read, the
/// in-flight guard dropped it, and the club list never resolved.
void main() {
  testWidgets('boot → menu → create player → begin career reaches HOME', (
    tester,
  ) async {
    // Tests can't load the native library — run the MockBridge (the default
    // provider only picks it on web; everywhere else it defaults to FrbBridge).
    await tester.pumpWidget(
      ProviderScope(
        overrides: [bridgeProvider.overrideWithValue(MockBridge())],
        child: const GoatApp(),
      ),
    );

    // Boot loads the bundled beats.json, then lands on the main menu.
    await tester.pumpAndSettle();
    expect(find.text('New Career'), findsOneWidget);

    await tester.tap(find.text('New Career'));
    await tester.pumpAndSettle();

    Future<void> pressStep(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    final name = find.byType(TextFormField);
    expect(tester.widget<TextFormField>(name).controller!.text, isEmpty);
    await tester.enterText(name, '   ');
    await tester.ensureVisible(find.text('Next'));
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a player name'), findsOneWidget);
    await tester.enterText(name, '  Nguyễn Minh  ');
    await pressStep('Asia');
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search countries'),
      'viet',
    );
    await tester.pumpAndSettle();
    expect(find.text('🇻🇳'), findsOneWidget);
    await tester.tap(find.text('Vietnam').last);
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    await pressStep('Next');
    await pressStep('CAM');
    await pressStep('Left');
    await pressStep('Next');
    expect(find.text('League'), findsOneWidget);
    expect(find.text('Club'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    for (final label in ['CAM', 'Left']) {
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
            .selected,
        isTrue,
      );
    }
    await pressStep('Next');
    await tester.ensureVisible(find.text('Begin Career'));
    await tester.tap(find.text('Begin Career'));
    await tester.pumpAndSettle();

    expect(find.byType(HomeShell), findsOneWidget);
    expect(find.textContaining('Vietnam'), findsOneWidget);
    Future<void> press(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    final front = find.byKey(const ValueKey('player-front'));
    final back = find.byKey(const ValueKey('player-back'));
    expect(find.text('Flip card'), findsNothing);
    await press(front);
    expect(find.text('Back to card'), findsNothing);
    for (final section in ['Attributes', 'Roles', 'Profile']) {
      await press(find.byTooltip('Next detail'));
      expect(find.text(section), findsOneWidget);
    }
    await press(back);
    expect(front, findsOneWidget);
    await press(find.text('More'));
    await press(find.text('Legacy'));
  });
}
