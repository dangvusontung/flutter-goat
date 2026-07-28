import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:goat_app/bridge/dtos.dart';
import 'package:goat_app/bridge/mock_bridge.dart';

/// Plays one full season via the week loop: train → auto-play, until the
/// season completes, then the mandatory season-end order.
Future<Map<String, dynamic>> playSeason(MockBridge b) async {
  await b.newGame('Deterministic Dan', 0, 0, 42, 1);
  var guard = 0;
  while (guard++ < 200) {
    final s = await b.advanceWeek();
    if (s.season_complete) break;
    if (s.week_training_done && s.week_fixtures.isNotEmpty) {
      await b.playRound(false);
    }
  }
  final settled = await b.applySeasonEnd();
  expect(settled.season_complete, isTrue);
  final awards = await b.getSeasonAwards();
  final legacy = await b.getLegacy();
  final offers = await b.getTransferOffers();
  final next = await b.startNextSeason();
  return {
    'next': next.toJson(),
    'awards': [
      for (final a in awards)
        [a.award_name, a.winner_name, a.runner_up, a.pc_won, a.pc_score, a.winner_score],
    ],
    'legacy': legacy.toJson(),
    'offers': [
      for (final o in offers) [o.club_name, o.wage],
    ],
  };
}

void main() {
  test(
    'a full season plays start-to-finish, deterministically from a seed',
    () async {
      final runA = await playSeason(MockBridge());
      final runB = await playSeason(MockBridge());
      expect(jsonEncode(runA), jsonEncode(runB));
      final next = GoatGameState.fromJson(runA['next'] as Map<String, dynamic>);
      expect(next.season_number, 2);
      expect(next.season_round, 0);
      expect(next.is_retired, isFalse);
    },
  );

  test('interactive match session resolves through beats', () async {
    final b = MockBridge();
    await b.loadBeatLibrary(File('assets/beats.json').readAsStringSync());
    var s = await b.newGame('Beat Bob', 4, 2, 7, 1);
    s = await b.advanceWeek(); // train
    expect(s.week_training_done, isTrue);

    final beat = await b.startInteractiveMatch();
    expect(beat, isNotNull);
    expect(beat!.choices, isNotEmpty);

    // Session lock: no other mutating calls while the session is active.
    await expectLater(b.advanceWeek(), throwsStateError);

    var outcome = await b.makeBeatChoice(0);
    while (!outcome!.is_complete) {
      outcome = await b.makeBeatChoice(1);
    }
    expect(outcome.final_result, isNotNull);
    expect(outcome.game_state, isNotNull);
    expect(outcome.game_state!.season_round, 1);
  });

  test(
    'load_beat_library rejects bad JSON, accepts the bundled asset',
    () async {
      final b = MockBridge();
      expect(await b.loadBeatLibrary('not json'), isFalse);
      expect(await b.loadBeatLibrary('{"situations": []}'), isFalse);
      expect(
        await b.loadBeatLibrary(File('assets/beats.json').readAsStringSync()),
        isTrue,
      );
    },
  );

  test('save/load round-trips the career', () async {
    const path = 'test_save_tmp.json';
    addTearDown(() {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    });
    final b = MockBridge();
    await b.newGame('Saver Sam', 3, 1, 99, 1);
    var s = await b.advanceWeek();
    if (s.week_training_done) {
      final r = await b.playRound(false);
      s = r.$1;
    }
    expect(await b.saveGame(path), isTrue);

    final reloaded = MockBridge();
    expect(await reloaded.loadGame('does_not_exist.json'), isNull);
    final loaded = await reloaded.loadGame(path);
    expect(loaded, isNotNull);
    expect(loaded!.player_name, s.player_name);
    expect(loaded.season_round, s.season_round);
    expect(loaded.ovr, s.ovr);
    expect(loaded.club_name, s.club_name);
  });
}
