import 'dart:convert';
import 'package:goat_app/src/rust/api.dart' show pitchRequest;
import 'package:goat_app/screens/pitch_report.dart';
import 'package:goat_app/screens/pitch_screen.dart';
import 'package:goat_app/screens/pitch_action_button.dart';
import 'package:goat_app/screens/live_pitch.dart';
import 'package:goat_app/screens/train_tab.dart';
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
/// From app/, run `cargo build --manifest-path rust/Cargo.toml` to build
/// the host library at the revision pinned by this Flutter application.
final _libPath =
    Platform.environment['GOAT_BRIDGE_LIB'] ??
    'rust/target/debug/libgoat_bridge.so';

void main() {
  setUpAll(() async {
    expect(
      File(_libPath).existsSync(),
      isTrue,
      reason:
          'run `cargo build --manifest-path rust/Cargo.toml` from app/ first',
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
      expect(await b.listNationalities(), contains('Vietnam'));
      final created = await b.newGame(
        'Nguyễn Minh',
        0,
        club,
        seed,
        1,
        nationality: 'Vietnam',
      );
      expect(created.nationality, 'Vietnam');
      await b.advanceWeek();
      expect(await b.saveGame(path), isTrue);
      Future<List<String>> play(int strategy) async {
        final loaded = (await b.loadGame(path))!;
        expect(loaded.player_name, 'Nguyễn Minh');
        expect(loaded.nationality, 'Vietnam');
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

  testWidgets(
    'full-time report crosses bounded batches and reloads from disk',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync();
      addTearDown(() => dir.deleteSync(recursive: true));
      final saved = await tester.runAsync(() async {
        Future<dynamic> send(Map cmd) async =>
            jsonDecode(await pitchRequest(command: jsonEncode(cmd)));
        final start = await send({
          'seed': 42,
          'engineVersion': 2,
          'scenario': 'strongStrong',
        });
        final id = start[0];
        var batch = start[1];
        await expectLater(
          send({'id': id, 'tick': -1, 'continue': true}),
          throwsA(anything),
        );
        final sync = await send({'id': id, 'sync': true});
        expect(sync['endTick'], batch['endTick']);
        expect(sync['decision'], batch['decision']);
        expect(sync['terminal'], batch['terminal']);
        expect(sync['names'], start[2]);
        expect(sync['ratings'], start[3]);
        bool second = false, added = false, restart = false, branched = false;
        while (true) {
          final frames = batch['frames'] as List;
          expect(frames.length, inInclusiveRange(1, 50));
          for (final f in frames) {
            second = second || f['clock'][0] == 2;
            added = added || f['clock'][1] > 13500;
          }
          restart = restart || batch['restart'] != null;
          if (batch['finished'] == true) break;
          final tick = batch['endTick'];
          final options = batch['decision']?['options'] as List?;
          final command = {
            'id': id,
            'tick': tick,
            if (options == null)
              'continue': true
            else
              'pick': options.contains('auto') ? 'auto' : options.first,
          };
          batch = await send(command);
          if (!branched && options != null && options.length > 1) {
            final undo = await send({
              'id': id,
              'tick': batch['endTick'],
              'undo': true,
            });
            expect(undo, tick);
            final replay = await send(command);
            expect(replay, batch);
            await send({'id': id, 'tick': replay['endTick'], 'undo': true});
            batch = await send({
              ...command,
              'pick': options.firstWhere((p) => p != command['pick']),
            });
            branched = true;
          }
        }
        expect([second, added, restart, branched], everyElement(isTrue));
        final cmd = {
          'id': id,
          'tick': batch['endTick'],
          'historyDir': dir.path,
          'saveReport': true,
        };
        final report = await send(cmd);
        expect(await send(cmd), report);
        await send({'seed': 43, 'training': true});
        expect(await send({'historyDir': dir.path, 'listReports': true}), [
          report['id'],
        ]);
        final loaded = await send({
          'historyDir': dir.path,
          'loadReport': report['id'],
        });
        expect(loaded, report);
        final rebuilt = await send({
          'historyDir': dir.path,
          'replayReport': report['id'],
        });
        expect(rebuilt['teams'], loaded['teams']);
        expect(rebuilt['actions'], loaded['actions']);
        return loaded as Map;
      });
      expect(saved, isNotNull);
      await tester.pumpWidget(MaterialApp(home: PitchReport(saved!)));
      expect(find.text('Final score'), findsOneWidget);
      await tester.tap(find.text('Highlights'));
      await tester.pumpAndSettle();
      expect(find.text('Kick-off'), findsWidgets);
      await tester.tap(find.text('All Actions'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets("pitch training restores a decision and replays its pick", (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 800);
    addTearDown(tester.view.reset);
    Future<void> settleBridge() async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await tester.pump();
      }
    }

    await tester.pumpWidget(
      const MaterialApp(home: PitchScreen(training: true)),
    );
    await settleBridge();
    final pick = find.text("Để AI xử lý");
    final roleMenu = tester
        .widgetList<PopupMenuButton<String>>(
          find.byType(PopupMenuButton<String>),
        )
        .firstWhere((w) => w.tooltip!.contains('bài tập'));
    roleMenu.onSelected!('attackPress');
    await settleBridge();
    final field = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is PitchPainter,
    );
    final painter = tester.widget<CustomPaint>(field).painter! as PitchPainter;
    final control = find.byType(PitchActionButton);
    for (var i = 0; i < 11; i++) {
      if (i == painter.controlled) continue;
      await tester.tapAt(
        tester.getTopLeft(field) +
            painter.screen(painter.position(i), tester.getSize(field)),
      );
      await tester.pump();
      if (control.evaluate().isNotEmpty) {
        final labels = tester.widget<PitchActionButton>(control).labels;
        expect(labels.first, 'Chuyền · ' + painter.names[i]);
        expect(
          labels
              .skip(1)
              .every((s) => s == null || s == 'Chọc khe · ' + painter.names[i]),
          isTrue,
        );
        break;
      }
    }
    expect(control, findsOneWidget);
    await tester.tap(control);
    await settleBridge();
    await tester.tap(find.byTooltip("Chọn lại pha trước"));
    await settleBridge();
    roleMenu.onSelected!('forward');
    await settleBridge();
    final fullPitch =
        tester.widget<CustomPaint>(field).painter! as PitchPainter;
    final destination =
        tester.getTopLeft(field) +
        fullPitch.screen(const Offset(3, 3), tester.getSize(field));
    await tester.tapAt(destination);
    await settleBridge();
    final marker = find.byKey(const ValueKey('point-marker'));
    expect((tester.getCenter(marker) - destination).distance, lessThan(1));
    final menu = find.byKey(const ValueKey('point-options'));
    final carry = find.descendant(of: menu, matching: find.text('Rê tới đây'));
    expect(carry, findsOneWidget);
    await tester.tap(carry);
    await settleBridge();
    expect(menu, findsNothing);
    await tester.tap(find.byTooltip("Chọn lại pha trước"));
    await settleBridge();
    Future<String> play() async {
      await tester.ensureVisible(pick);
      await tester.tap(pick);
      await settleBridge();
      await tester.tap(find.byTooltip("Đến pha chọn"));
      await tester.pump();
      return tester.widget<Text>(find.textContaining("San hô").first).data!;
    }

    final played = await play();
    await tester.tap(find.byTooltip("Chọn lại pha trước"));
    await settleBridge();
    expect(pick, findsOneWidget);
    expect(await play(), played);

    await tester.pumpWidget(
      const MaterialApp(
        home: PitchScreen(key: ValueKey('timed drill'), training: true),
      ),
    );
    await settleBridge();
    await tester.tap(pick);
    await settleBridge();
    for (var i = 0; i < 361; i++) {
      if (pick.evaluate().isNotEmpty) {
        await tester.ensureVisible(pick);
        await tester.tap(pick);
        await settleBridge();
      }
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('Hết lượt tập'), findsOneWidget);
    await tester.tap(find.text('Tập lại · 90 giây'));
    await settleBridge();
    expect(pick, findsOneWidget);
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
    await tap(find.text('Next'));
    await tap(find.text('Next'));
    await tap(find.text('Begin Career'));
    expect(find.text('Nguyễn Minh'), findsOneWidget);
    await tap(find.text('Train'));
    final trainingScroll = find.descendant(
      of: find.byType(TrainTab),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Set routine'),
      350,
      scrollable: trainingScroll,
    );
    icon('train');
    // Lay out the next list items after the routine button scrolls into view.
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Advance week'),
      350,
      scrollable: trainingScroll,
    );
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
