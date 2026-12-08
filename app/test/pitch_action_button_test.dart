import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goat_app/screens/pitch_action_button.dart';

void main() {
  testWidgets('tap and held swipes commit one valid action on release', (
    tester,
  ) async {
    final picks = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: InteractiveViewer(
          child: Center(
            child: SizedBox.square(
              dimension: 48,
              child: PitchActionButton(
                labels: const ['pass', 'loft', 'through', 'left', 'right'],
                onPick: picks.add,
              ),
            ),
          ),
        ),
      ),
    );
    final button = find.byType(PitchActionButton);
    await tester.tap(button);
    for (final delta in [
      const Offset(0, -35),
      const Offset(0, 35),
      const Offset(-35, 0),
      const Offset(35, 0),
    ]) {
      final gesture = await tester.startGesture(tester.getCenter(button));
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveBy(delta);
      await tester.pump();
      final label = delta.dy < 0
          ? 'loft'
          : delta.dy > 0
          ? 'through'
          : delta.dx < 0
          ? 'left'
          : 'right';
      expect(find.text(label), findsOneWidget);
      final displacement =
          tester.getCenter(find.text(label)) - tester.getCenter(button);
      expect(
        displacement.dx * delta.dx + displacement.dy * delta.dy,
        greaterThan(0),
      );
      await gesture.up();
      await tester.pump();
    }
    expect(picks, [0, 1, 2, 3, 4]);
  });
}
