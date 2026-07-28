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
const _libPath =
    '/home/tungdvs/projects/goat-rust/target/debug/libgoat_bridge.so';

void main() {
  setUpAll(() async {
    expect(
      File(_libPath).existsSync(),
      isTrue,
      reason: 'run `cargo build -p goat-bridge` in the goat-rust repo first',
    );
    await RustLib.init(externalLibrary: ExternalLibrary.open(_libPath));
  });

  test('boot → new game → train → auto-play → table, against the real core',
      () async {
    final bridge = FrbBridge();

    // Bootstrap (CLIENT-IMPL §2): the real beats.json must parse.
    final beats = File('assets/beats.json').readAsStringSync();
    expect(await bridge.loadBeatLibrary(beats), isTrue);

    expect(await bridge.hasActiveGame(), isFalse);

    // The real world gen produces multiple divisions for the picker.
    final clubs = await bridge.listClubs();
    expect(clubs, isNotEmpty);
    expect(clubs.map((c) => c.div_idx).toSet().length, greaterThan(1));

    final first = clubs.first;
    var s = await bridge.newGame('Parity Pat', 0, first.club_id, 42, 1);
    expect(s.player_name, 'Parity Pat');
    expect(s.season_number, 1);
    // CLIENT-IMPL §5.1 still documents 22, but the world was scaled up
    // (goat-world: CLUBS_PER_DIV 20 → (20-1)*2 = 38). The snapshot is
    // authoritative — the app never hardcodes the round count.
    expect(s.rounds_per_season, 38);
    // The picker world (PICKER_WORLD_SEED) and the career world (seed 42) are
    // different generations — club_id is a stable index, names/divs differ.
    expect(s.div_name, isNotEmpty);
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
  });
}
