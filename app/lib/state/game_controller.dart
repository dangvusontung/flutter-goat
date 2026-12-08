import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/bridge_api.dart';
import '../bridge/dtos.dart';
import '../bridge/frb_bridge.dart';
import '../bridge/mock_bridge.dart';

/// The bridge seam. The real flutter_rust_bridge bindings (FrbBridge) are the
/// default everywhere the native library can load; web and tests use the
/// self-contained MockBridge (tests override this provider explicitly).
final bridgeProvider =
    Provider<BridgeApi>((ref) => kIsWeb ? MockBridge() : FrbBridge());

final gameControllerProvider =
    NotifierProvider<GameController, ControllerState>(GameController.new);

class ControllerState {
  /// The latest GoatGameState snapshot — the only truth the UI renders.
  final GoatGameState? snapshot;

  /// A bridge call is in flight; buttons must be disabled (no concurrent
  /// calls — the core is a singleton).
  final bool busy;

  /// An interactive match beat session is open. While true, all other
  /// mutating actions are blocked (session lock).
  final bool beatSessionActive;

  /// Last bridge error, surfaced as a snackbar and cleared on the next call.
  final String? error;

  const ControllerState({
    this.snapshot,
    this.busy = false,
    this.beatSessionActive = false,
    this.error,
  });

  ControllerState copyWith({
    GoatGameState? snapshot,
    bool? busy,
    bool? beatSessionActive,
    bool clearSnapshot = false,
    bool clearError = false,
    String? error,
  }) => ControllerState(
    snapshot: clearSnapshot ? null : (snapshot ?? this.snapshot),
    busy: busy ?? this.busy,
    beatSessionActive: beatSessionActive ?? this.beatSessionActive,
    error: clearError ? null : (error ?? this.error),
  );
}

/// Owns the latest snapshot, wraps every bridge fn as a typed action, and
/// serializes bridge calls (in-flight guard + interactive session lock).
/// Contains zero game logic — it only relays calls and snapshots.
class GameController extends Notifier<ControllerState> {
  @override
  ControllerState build() => const ControllerState();

  BridgeApi get _bridge => ref.read(bridgeProvider);

  /// Serializes bridge calls: drops a mutating call if one is in flight, and
  /// blocks mutating calls while an interactive match session is active.
  ///
  /// Read-only calls (`mutating: false`) never touch `busy`: widgets create
  /// their read futures during build, so toggling state from a read would
  /// rebuild the widget mid-flight and the rebuilt read would be dropped by
  /// the guard — an infinite spinner. Reads also stay silent on failure for
  /// the same reason (no error-state rebuild loop).
  Future<T?> _run<T>(Future<T> Function() call, {bool mutating = true}) async {
    if (!mutating) {
      try {
        return await call();
      } catch (_) {
        return null;
      }
    }
    if (state.busy) return null;
    if (state.beatSessionActive) {
      state = state.copyWith(
        error: 'Interactive match in progress — finish it first.',
      );
      return null;
    }
    state = state.copyWith(busy: true, clearError: true);
    try {
      return await call();
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return null;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  // ------------------------------------------------------------- boot

  /// Bridge fn: load_beat_library. Call once at startup. Returns parse ok.
  Future<bool> loadBeatLibrary(String json) => _run(
    () => _bridge.loadBeatLibrary(json),
    mutating: false,
  ).then((v) => v ?? false);

  Future<List<String>> listNationalities() => _bridge.listNationalities();
  Future<List<ClubDto>> listClubs(int seed) => _bridge.listClubs(seed);

  Future<List<CreationRole>> listRolesForCreation() => _bridge.listRolesForCreation();

  /// Bridge fn: has_active_game.
  Future<bool> hasActiveGame() =>
      _run(_bridge.hasActiveGame, mutating: false).then((v) => v ?? false);

  /// Bridge fn: get_state — read-only snapshot refresh, no mutation.
  Future<GoatGameState?> getState() =>
      _run<GoatGameState?>(_bridge.getState, mutating: false);

  // -------------------------------------------------------------- game

  /// Bridge fn: new_game. `lifestyle` is ignored by the core — pass 1.
  Future<void> newGame(
    String playerName,
    int position,
    int clubId,
    int seed, {
    int lifestyle = 1,
    int? primaryRole,
    String? nationality,
  }) async {
    final s = await _run(
      () => _bridge.newGame(playerName, position, clubId, seed, lifestyle, primaryRole: primaryRole, nationality: nationality),
    );
    if (s != null) state = state.copyWith(snapshot: s);
  }

  Future<List<AttrDto>> getAttributes() =>
      _run(_bridge.getAttributes, mutating: false).then((v) => v ?? const []);

  Future<FamilyDto?> getFamilies() => _run(_bridge.getFamilies, mutating: false);

  Future<List<RoleDto>> getRoles() =>
      _run(_bridge.getRoles, mutating: false).then((v) => v ?? const []);

  Future<List<PeerDto>> getPeers() =>
      _run(_bridge.getPeers, mutating: false).then((v) => v ?? const []);

  /// Bridge fn: set_routine.
  Future<void> setRoutine(List<int> attrIds, int intensity) async {
    final s = await _run(() => _bridge.setRoutine(attrIds, intensity));
    if (s != null) state = state.copyWith(snapshot: s);
  }

  /// Bridge fn: advance_week.
  Future<void> advanceWeek() async {
    final s = await _run(_bridge.advanceWeek);
    if (s != null) state = state.copyWith(snapshot: s);
  }

  /// Bridge fn: advance_weeks(n) — fast-forward, stops on noteworthy events.
  Future<void> advanceWeeks(int n) async {
    final s = await _run(() => _bridge.advanceWeeks(n));
    if (s != null) state = state.copyWith(snapshot: s);
  }

  /// Bridge fn: play_round(false) — auto-play the current round.
  /// Returns the match result for immediate display.
  Future<MatchResultDto?> playRoundAuto() async {
    final r = await _run(() => _bridge.playRound(false));
    if (r != null) state = state.copyWith(snapshot: r.$1);
    return r?.$2;
  }

  // --------------------------------------------- interactive match session

  /// Bridge fn: start_interactive_match. Opens the session lock.
  Future<ActiveBeatDto?> startInteractiveMatch() async {
    final beat = await _run(_bridge.startInteractiveMatch);
    if (beat != null) state = state.copyWith(beatSessionActive: true);
    return beat;
  }

  /// Bridge fn: make_beat_choice. The only mutating call allowed while the
  /// session lock is held.
  Future<BeatOutcomeDto?> makeBeatChoice(int choiceIdx) async {
    if (state.busy || !state.beatSessionActive || choiceIdx < 0 || choiceIdx > 255) return null;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final outcome = await _bridge.makeBeatChoice(choiceIdx);
      if (outcome == null) {
        // Rust keeps the current beat open for a retry.
        state = state.copyWith(error: 'Choice unavailable. Try again.');
        return null;
      }
      if (outcome.is_complete) {
        state = state.copyWith(
          beatSessionActive: false,
          snapshot: outcome.game_state ?? state.snapshot,
        );
      }
      return outcome;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return null;
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  /// Session-lock escape hatch: the player navigated away mid-match, so
  /// auto-resolve the round with play_round(false) (CLIENT-IMPL §7).
  Future<void> abandonInteractiveMatch() async {
    if (!state.beatSessionActive) return;
    state = state.copyWith(beatSessionActive: false);
    await playRoundAuto();
  }

  // -------------------------------------------------------------- reads

  Future<List<TableRowDto>> getTable() =>
      _run(_bridge.getTable, mutating: false).then((v) => v ?? const []);

  // ------------------------------------------- season end (order mandatory)

  /// Step 1 — bridge fn: apply_season_end.
  Future<void> applySeasonEnd() async {
    final s = await _run(_bridge.applySeasonEnd);
    if (s != null) state = state.copyWith(snapshot: s);
  }

  /// Step 2 — bridge fn: get_season_awards.
  Future<List<AwardDto>> getSeasonAwards() =>
      _run(_bridge.getSeasonAwards, mutating: false).then((v) => v ?? const []);

  /// Step 3 (and Legacy tab) — bridge fn: get_legacy.
  Future<LegacyDto?> getLegacy() => _run(_bridge.getLegacy, mutating: false);

  /// Step 4 — bridge fn: get_transfer_offers.
  Future<List<TransferOfferDto>> getTransferOffers() => _run(
    _bridge.getTransferOffers,
    mutating: false,
  ).then((v) => v ?? const []);

  /// Step 4 — bridge fn: accept_transfer(club_id, wage, length).
  Future<void> acceptTransfer(int clubId, int wage, int length) async {
    final s = await _run(() => _bridge.acceptTransfer(clubId, wage, length));
    if (s != null) state = state.copyWith(snapshot: s);
  }

  /// Step 4 — bridge fn: agitate_for_transfer.
  Future<void> agitateForTransfer() async {
    final s = await _run(_bridge.agitateForTransfer);
    if (s != null) state = state.copyWith(snapshot: s);
  }

  /// Step 5 — bridge fn: start_next_season.
  Future<void> startNextSeason() async {
    final s = await _run(_bridge.startNextSeason);
    if (s != null) state = state.copyWith(snapshot: s);
  }

  // ------------------------------------------------------------ save/load

  /// Bridge fn: save_game(path) -> bool.
  Future<bool> saveGame(String path) =>
      _run(() => _bridge.saveGame(path)).then((v) => v ?? false);

  /// Bridge fn: `load_game(path) -> Option<GoatGameState>`.
  /// Null = missing/corrupt; caller reports it and stays on the menu.
  Future<GoatGameState?> loadGame(String path) async {
    final s = await _run(() => _bridge.loadGame(path));
    if (s != null) state = state.copyWith(snapshot: s);
    return s;
  }

  // ---------------------------------------------------------- retirement

  /// Bridge fn: retire.
  Future<void> retire() async {
    final s = await _run(_bridge.retire);
    if (s != null) state = state.copyWith(snapshot: s);
  }

  /// Back to the main menu (drops the snapshot; the bridge keeps its state,
  /// as the real singleton would).
  void leaveCareer() {
    state = const ControllerState();
  }
}
