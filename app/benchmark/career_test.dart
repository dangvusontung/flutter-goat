import 'dart:io';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goat_app/bridge/frb_bridge.dart';
import 'package:goat_app/src/rust/frb_generated.dart';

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
  test('full careers', () async {
    final bridge = FrbBridge();
    expect(
      await bridge.loadBeatLibrary(
        File('assets/beats.json').readAsStringSync(),
      ),
      isTrue,
    );
    final runs = int.parse(Platform.environment['CAREERS'] ?? '3');
    final firstSeed = int.parse(Platform.environment['FIRST_SEED'] ?? '42');
    expect(runs, greaterThan(0));
    for (var i = 0; i < runs; i++) {
      final club = (await bridge.listClubs(firstSeed + i)).first.club_id;
      final clock = Stopwatch()..start();
      var s = await bridge.newGame('Career Bot', 0, club, firstSeed + i, 1);
      var rounds = 0;
      var appearances = 0;
      while (!s.is_retired) {
        expect(s.season_number, lessThan(50));
        var steps = 0;
        while (!s.season_complete && !s.is_retired) {
          expect(++steps, lessThan(200));
          if (s.is_break_week || !s.week_training_done) {
            s = await bridge.advanceWeek();
          } else {
            final (after, result) = await bridge.playRound(false);
            if (result.rating_label.isNotEmpty &&
                result.rating_label != "SUSPENDED") {
              appearances++;
            }
            s = after;
            rounds++;
          }
        }
        if (s.is_retired) break;
        s = await bridge.applySeasonEnd();
        await bridge.getSeasonAwards();
        await bridge.getLegacy();
        if (s.is_retired) break;
        if (s.age_years >= 40) {
          s = await bridge.retire();
          expect(s.is_retired, isTrue);
          break;
        }
        await bridge.getTransferOffers();
        s = await bridge.startNextSeason();
      }
      stdout.writeln(
        'seed=${firstSeed + i} seasons=${s.season_number} age=${s.age_years} rounds=$rounds appearances=$appearances ms=${clock.elapsedMilliseconds}',
      );
    }
  }, timeout: Timeout.none);
}
