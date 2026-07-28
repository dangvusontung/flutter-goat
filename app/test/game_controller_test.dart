import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goat_app/bridge/bridge_api.dart';
import 'package:goat_app/bridge/dtos.dart';
import 'package:goat_app/state/game_controller.dart';

GoatGameState _state(int round) => GoatGameState(
      player_name: 'T',
      age_years: 17,
      age_weeks_in_year: 0,
      energy: 90,
      ovr: 55,
      injury_weeks: 0,
      position: 0,
      club_name: 'FC',
      div_name: 'Premier Division',
      nationality: 'England',
      season_number: 1,
      season_round: round,
      rounds_per_season: 7,
      form: 50,
      season_goals: 0,
      season_matches: round,
      is_suspended: false,
      contract_seasons_left: 3,
      wage_annual: 1000000,
      savings: 0,
      power_ladder: 0,
      yellow_cards_season: 0,
      discipline_rep: 0,
      career_goals: 0,
      career_matches: round,
      career_seasons: 0,
      league_titles: 0,
      player_of_year_wins: 0,
      sporting_rep: 50,
      club_fan_rep: 50,
      character_rep: 50,
      lifestyle: 1,
      is_retired: false,
      has_rival: false,
      rival_name: '',
      routine_intensity: 1,
      routine_focus_attr_names: const [],
      last_events: const [],
      calendar_week: round,
      calendar_weeks: 8,
      calendar_week_label: 'S1 W${round + 1}',
      is_break_week: false,
      week_fixtures: const [],
      week_fixtures_played: 0,
      week_training_done: true,
    );

/// A bridge whose advanceWeek blocks until released, to prove the controller
/// serializes calls (no concurrent bridge calls — guide §1/§5).
class _SlowBridge implements BridgeApi {
  int advanceCalls = 0;
  final completer = Completer<void>();

  @override
  Future<GoatGameState> advanceWeek() async {
    advanceCalls++;
    await completer.future;
    return _state(advanceCalls);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  test(
    'GameController serializes bridge calls and updates the snapshot',
    () async {
      final bridge = _SlowBridge();
      final container = ProviderContainer(
        overrides: [bridgeProvider.overrideWithValue(bridge)],
      );
      addTearDown(container.dispose);
      final controller = container.read(gameControllerProvider.notifier);

      // First call goes in flight; a concurrent second call must be dropped.
      final first = controller.advanceWeek();
      await pumpEventQueue();
      expect(container.read(gameControllerProvider).busy, isTrue);
      await controller.advanceWeek(); // ignored: one call in flight
      expect(bridge.advanceCalls, 1);

      bridge.completer.complete();
      await first;
      final state = container.read(gameControllerProvider);
      expect(state.busy, isFalse);
      expect(state.snapshot, isNotNull);
      expect(state.snapshot!.season_round, 1);
      expect(state.snapshot!.week_training_done, isTrue);
    },
  );

  test('mutating actions are blocked while a beat session is active', () async {
    final bridge = _SlowBridge();
    final container = ProviderContainer(
      overrides: [bridgeProvider.overrideWithValue(bridge)],
    );
    addTearDown(container.dispose);
    // Force the session lock on.
    container.read(gameControllerProvider.notifier).state =
        const ControllerState(beatSessionActive: true);
    final controller = container.read(gameControllerProvider.notifier);
    await controller.advanceWeek();
    expect(bridge.advanceCalls, 0);
    expect(container.read(gameControllerProvider).error, isNotNull);
  });
}
