import 'package:goat_app/screens/live_pitch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goat_app/main.dart';
import 'package:goat_app/state/game_controller.dart';
import 'package:goat_app/screens/career_label.dart';
import 'dart:io';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goat_app/bridge/frb_bridge.dart';
import 'package:goat_app/src/rust/frb_generated.dart';

/// Real-bridge parity test: loads the compiled goat-bridge cdylib on the
/// host VM via frb's external-library mechanism and exercises a handful of
/// calls against the REAL Rust core (not the mock).
///
/// Prerequisite: `cargo build -p goat-bridge` in the goat-rust repo produces
/// target/debug/libgoat_bridge.so. If that file is missing this test fails
/// loudly — rebuild it; do not skip silently.
final _libPath =
    Platform.environment['GOAT_BRIDGE_LIB'] ??
    '../../goat-rust/target/debug/libgoat_bridge.so';

void main() {
  setUpAll(() async {
    expect(
      File(_libPath).existsSync(),
      isTrue,
      reason: 'run `cargo build -p goat-bridge` in the goat-rust repo first',
    );
    await RustLib.init(externalLibrary: ExternalLibrary.open(_libPath));
  });

  test(
    'boot → new game → train → auto-play → table, against the real core',
    () async {
      final bridge = FrbBridge();

      final roles = await bridge.listRolesForCreation();
      expect(roles, hasLength(14));

      expect(await bridge.hasActiveGame(), isFalse);

      // The real world gen produces multiple divisions for the picker.
      final clubs = await bridge.listClubs(42);
      expect(clubs, isNotEmpty);
      expect(clubs.map((c) => c.div_idx).toSet().length, greaterThan(1));

      final first = clubs.first;
      var s = await bridge.newGame(
        'Parity Pat',
        0,
        first.club_id,
        42,
        1,
        primaryRole: roles.last.id,
      );
      expect(s.player_name, 'Parity Pat');
      expect(s.season_number, 1);
      // CLIENT-IMPL §5.1 still documents 22, but the world was scaled up
      // (goat-world: CLUBS_PER_DIV 20 → (20-1)*2 = 38). The snapshot is
      // authoritative — the app never hardcodes the round count.
      expect(s.rounds_per_season, 38);
      expect(s.club_name, first.name);
      expect(s.div_name, first.div_name);
      expect(await bridge.hasActiveGame(), isTrue);

      // A short weekly loop: train, then auto-play a round.
      s = await bridge.advanceWeek();
      expect(s.week_training_done, isTrue);

      final (after, result) = await bridge.playRound(false);
      expect(after.season_round, greaterThanOrEqualTo(1));
      expect(result.player_output, inInclusiveRange(0, 100));

      final table = await bridge.getTable();
      expect(table, isNotEmpty);
      expect(table.where((r) => r.is_player_club), hasLength(1));

      // Read-only queries against the same singleton.
      expect(await bridge.getAttributes(), hasLength(30));
      expect(await bridge.getRoles(), isNotEmpty);
      expect(await bridge.getPeers(), isNotEmpty);
      final state = await bridge.getState();
      expect(state, isNotNull);
      expect(state!.season_round, after.season_round);
    },
  );

  test('save, replay choices and transfer with current Rust', () async {
    final b = FrbBridge();
    final dir = Directory.systemTemp.createTempSync();
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/career';
    var failures = 0;
    for (final seed in [42, 43, 44]) {
      final club = (await b.listClubs(seed)).first.club_id;
      await b.newGame('Nguyễn Minh', 0, club, seed, 1);
      await b.advanceWeek();
      expect(await b.saveGame(path), isTrue);
      Future<List<String>> play(int strategy) async {
        final loaded = (await b.loadGame(path))!;
        expect(loaded.player_name, 'Nguyễn Minh');
        expect(loaded.season_round, 0);
        var beat = await b.startInteractiveMatch();
        expect(beat, isNotNull);
        expect(await b.makeBeatChoice(255), isNull);
        final trace = <String>[];
        while (beat != null) {
          final i = strategy == 0 ? 0 : beat.choices.length - 1;
          final o = (await b.makeBeatChoice(i))!;
          if (!o.success) failures++;
          trace.add(
            '${beat.choices[i].text} ${o.success} ${o.output_delta} ${o.goals_for}-${o.goals_against} ${o.player_output}',
          );
          beat = o.next_beat;
        }
        expect((await b.getState())!.season_round, 1);
        return trace;
      }

      final first = await play(0);
      expect(await play(0), first);
      final last = await play(1);
      debugPrint('$seed first ${first.last} / last ${last.last}');
    }
    expect(failures, greaterThan(0));
    var s = (await b.getState())!;
    while (s.season_number <= 15) {
      while (!s.season_complete) {
        s = s.is_break_week || !s.week_training_done
            ? await b.advanceWeek()
            : (await b.playRound(false)).$1;
      }
      await b.applySeasonEnd();
      if ((await b.getTransferOffers()).isEmpty) {
        s = await b.startNextSeason();
        continue;
      }
      final season = s.season_number;
      final offer = (await b.getTransferOffers()).first;
      await b.acceptTransfer(offer.club_id, offer.wage, offer.length);
      s = await b.startNextSeason();
      expect(s.club_name, offer.club_name);
      expect(s.season_number, season + 1);
      debugPrint("Transfer S$season to ${s.club_name}");
      return;
    }
    fail("No offer");
  });

  testWidgets('career icons and interactive match with real Rust', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final bridge = FrbBridge();
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 80));
      }
    }

    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.tap(target);
      await settle();
    }

    void icon(String name) {
      expect(
        find.byWidgetPredicate((w) => w is CareerLabel && w.icon == name),
        findsOneWidget,
      );
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [bridgeProvider.overrideWithValue(bridge)],
        child: const GoatApp(),
      ),
    );
    await settle();
    icon('start');
    await tap(find.text('New Career'));
    await tester.enterText(find.byType(TextFormField), '  Nguyễn Minh  ');
    await tap(find.text('Begin Career'));
    expect(find.text('Nguyễn Minh'), findsOneWidget);
    await tap(find.text('Train'));
    await tester.scrollUntilVisible(
      find.text('Set routine'),
      350,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    icon('train');
    await tap(find.text('Advance week'));
    await tap(find.text('Match'));
    icon('friendly');
    icon('play');
    await tap(find.text('Demo • Chuyền hay sút?'));
    Future<void> animateAttack() async {
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    await animateAttack();
    await tap(find.text('Chuyền'));
    await animateAttack();
    expect(find.textContaining('Vào!'), findsOneWidget);
    await tap(find.text('Chơi lại'));
    await animateAttack();
    await tap(find.text('Sút'));
    await animateAttack();
    expect(find.textContaining('Cản phá!'), findsOneWidget);
    await tester.pageBack();
    await settle();
    await tap(find.text('Play interactive'));
    expect(
      tester.widget<LivePitch>(find.byType(LivePitch)).zone,
      inInclusiveRange(0, 4),
    );
    final cue = tester
        .widget<Text>(find.textContaining('Difficulty').first)
        .data!;
    expect(cue, isNot(contains('—')));
    await tap(find.text('Table'));
    await tap(find.text('Match'));
    expect(find.text(cue), findsWidgets);
    var choices = 0;
    while (find.textContaining('Beat ').evaluate().isNotEmpty && choices < 50) {
      await tap(find.byWidgetPredicate((w) => w is FilledButton).first);
      choices++;
      expect(find.textContaining('′ ·'), findsWidgets);
      tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position
          .jumpTo(0);
      await tester.pump();
    }
    expect(choices, greaterThan(0));
    await tester.scrollUntilVisible(
      find.textContaining("FT "),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(
      find
          .textContaining("Form ")
          .evaluate()
          .any((e) => (e.widget as Text).data!.contains("→")),
      isTrue,
    );
    final score = tester.widget<Text>(find.textContaining('FT ')).data;
    final rating = tester
        .widget<Text>(find.textContaining('Your rating:'))
        .data;
    debugPrint('$choices choices, $score, $rating');
    await tap(find.text('Table'));
  });
}
