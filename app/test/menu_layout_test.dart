import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goat_app/bridge/mock_bridge.dart';
import 'package:goat_app/career_theme.dart';
import 'package:goat_app/screens/main_menu.dart';
import 'package:goat_app/state/game_controller.dart';

void main() {
  for (final size in [const Size(320, 568), const Size(900, 400)]) {
    testWidgets('Career menu with enlarged text at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [bridgeProvider.overrideWithValue(MockBridge())],
          child: MaterialApp(
            theme: careerTheme(),
            home: const MainMenuScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in ['New Career', 'Load Career']) {
        final action = find.text(label);
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        expect(action.hitTestable(), findsOneWidget);
      }
    });
  }
}
