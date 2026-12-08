import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goat_app/screens/pitch_report.dart';

void main() {
  testWidgets('reports preserve outcomes, scorer identities and added time', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    int order = 0;
    Map entry(
      int action,
      dynamic kind,
      int team,
      int? actor,
      int? controller, [
      Map? execution,
    ]) => {
      'action': action,
      'order': order++,
      'tick': 14102,
      'incident': kind,
      'team': team,
      'actor': actor,
      'controller': controller,
      if (execution != null) 'execution': execution,
    };
    final totals = {
      for (final field in [
        'goals',
        'shots',
        'onTarget',
        'controlledTicks',
        'attempts',
        'completions',
        'corners',
        'fouls',
        'offsides',
        'yellow',
        'red',
      ])
        field: 0,
    };
    final report = {
      'firstHalfTicks': 14500,
      'teams': [totals, totals],
      'names': [for (var i = 0; i < 22; i++) 'Player $i'],
      'details': {
        'deliveries': [
          [1, 'cross'],
        ],
        'restarts': [],
      },
      'actions': [
        entry(1, 'passPlayed', 0, 2, null, {'receiver': 7}),
        entry(1, 'passCompleted', 0, 2, 7),
        entry(2, 'shotTaken', 0, 7, null),
        entry(2, 'goalAwarded', 0, 7, null),
        entry(3, 'feintFailed', 0, 7, 7),
        entry(4, 'takeOnLost', 0, 7, 17),
        entry(4, 'tackleWon', 1, 17, 17),
        entry(5, 'goalAwarded', 1, 2, null),
        entry(6, 'caution', 0, 2, null),
        entry(6, 'dismissal', 0, 2, null),
      ],
    };
    await tester.pumpWidget(MaterialApp(home: PitchReport(report)));
    expect(find.text('—'), findsNWidgets(2));
    await tester.tap(find.text('All Actions'));
    await tester.pumpAndSettle();
    expect(find.text('Cross completed'), findsOneWidget);
    expect(find.text('Failed step-over'), findsOneWidget);
    expect(find.text('Failed take-on'), findsOneWidget);
    expect(find.textContaining('Tackle: Player 17'), findsOneWidget);
    await tester.tap(find.text('Highlights'));
    await tester.pumpAndSettle();
    expect(find.text('Goal · 1–0'), findsOneWidget);
    expect(find.text('Player 7 · Assist: Player 2'), findsOneWidget);
    expect(find.text('Own goal · 1–1'), findsOneWidget);
    expect(find.text('Second yellow · dismissal'), findsOneWidget);
    expect(find.text('45+2′'), findsWidgets);
    expect(find.text('Failed take-on'), findsNothing);
  });
}
