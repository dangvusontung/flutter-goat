import 'dtos.dart';

/// The seam between the Flutter renderer and the game core.
///
/// This mirrors the bridge surface marked [NOW] in FLUTTER-APP-GUIDE.md /
/// docs/CLIENT-IMPL.md §4. Methods are camelCase Dart; each doc comment names
/// the snake_case bridge fn it wraps. Implemented by FrbBridge (real
/// flutter_rust_bridge bindings, Android) and MockBridge (web/tests).
///
/// Contract (from the guide):
/// - Every mutating call returns a fresh [GoatGameState] snapshot — treat it
///   as the new truth, never cache derived values.
/// - No concurrent calls (the core holds a singleton). The GameController
///   serializes; implementations may assume one call in flight.
/// - Interactive matches lock the session: while a beat session is active,
///   no other mutating call is allowed; [playRound] auto-resolves it.
abstract class BridgeApi {
  /// Bridge fn: `has_active_game() -> bool`. Use to decide whether to show
  /// "Continue" on the main menu before calling [getState].
  Future<bool> hasActiveGame();

  /// Bridge fn: `get_state() -> Option<GoatGameState>`. Read-only snapshot;
  /// null if no game is loaded.
  Future<GoatGameState?> getState();

  /// Bridge fn: `load_beat_library(json) -> bool`.
  /// Returns false if the JSON doesn't parse — caller falls back to the
  /// bundled asset. Call once at boot, before any match.
  Future<bool> loadBeatLibrary(String json);

  /// Bridge fn: `list_clubs(seed) -> List<ClubDto>`.
  Future<List<ClubDto>> listClubs(int seed);
  Future<List<String>> listNationalities();
  Future<List<CreationRole>> listRolesForCreation();

  /// Bridge fn: `new_game_with_nationality(player_name, position, club_id, seed, lifestyle, primary_role, nationality)`.
  /// `position` is the u8 index 0-7 of ST/W/WM/CAM/CM/DM/FB/CB.
  /// `seed` is a u64; `lifestyle` is ignored by the core (FFI compat) — pass 1.
  Future<GoatGameState> newGame(
    String playerName,
    int position,
    int clubId,
    int seed,
    int lifestyle, {int? primaryRole, String? nationality}
  );

  /// Bridge fn: `get_attributes() -> List<AttrDto>`.
  Future<List<AttrDto>> getAttributes();

  /// Bridge fn: `get_families() -> FamilyDto` (the six family averages).
  Future<FamilyDto> getFamilies();

  /// Bridge fn: `get_roles() -> List<RoleDto>` (sorted by rating).
  Future<List<RoleDto>> getRoles();

  /// Bridge fn: `get_peers() -> List<PeerDto>` (the 8-player cohort).
  Future<List<PeerDto>> getPeers();

  /// Bridge fn: `set_routine(attr_ids, intensity)`.
  /// `intensity`: 0=Low 1=Medium 2=High.
  Future<GoatGameState> setRoutine(List<int> attrIds, int intensity);

  /// Bridge fn: `advance_week()`. Single-step the week loop.
  Future<GoatGameState> advanceWeek();

  /// Bridge fn: `advance_weeks(n)`. Fast-forward; stops early on the first
  /// week whose `last_events` is non-empty (manage-by-exception).
  Future<GoatGameState> advanceWeeks(int n);

  /// Bridge fn: `play_round(interactive) -> (GoatGameState, MatchResultDto)`.
  /// ⚠️ The `interactive` flag is currently ignored by the core (always
  /// auto-plays). Interactive matches only exist through
  /// [startInteractiveMatch]/[makeBeatChoice]. Also used to auto-resolve an
  /// abandoned interactive session.
  Future<(GoatGameState, MatchResultDto)> playRound(bool interactive);

  /// Bridge fn: `start_interactive_match() -> Option<ActiveBeatDto>`.
  /// Opens a beat session and returns the first beat, or null if none.
  Future<ActiveBeatDto?> startInteractiveMatch();

  /// Bridge fn: `make_beat_choice(choice_idx) -> Option<BeatOutcomeDto>`.
  /// Null means no match session is active.
  Future<BeatOutcomeDto?> makeBeatChoice(int choiceIdx);

  /// Bridge fn: `get_table() -> List<TableRowDto>`.
  Future<List<TableRowDto>> getTable();

  /// Season-end flow — ORDER IS MANDATORY (CLIENT-IMPL §7.5):
  /// applySeasonEnd → getSeasonAwards → getLegacy → transfer step →
  /// startNextSeason.

  /// Bridge fn: `apply_season_end()` (step 1).
  Future<GoatGameState> applySeasonEnd();

  /// Bridge fn: `get_season_awards() -> List<AwardDto>` (step 2).
  Future<List<AwardDto>> getSeasonAwards();

  /// Bridge fn: `get_legacy() -> LegacyDto` (step 3, also the Legacy tab).
  Future<LegacyDto> getLegacy();

  /// Bridge fn: `get_transfer_offers() -> List<TransferOfferDto>` (step 4).
  Future<List<TransferOfferDto>> getTransferOffers();

  /// Bridge fn: `accept_transfer(club_id, wage, length)` (step 4). Pass the
  /// values straight from the chosen [TransferOfferDto].
  Future<GoatGameState> acceptTransfer(int clubId, int wage, int length);

  /// Bridge fn: `agitate_for_transfer()` (step 4 — push for more offers).
  Future<GoatGameState> agitateForTransfer();

  /// Bridge fn: `start_next_season()` (step 5).
  Future<GoatGameState> startNextSeason();

  /// Bridge fn: `save_game(path) -> bool`.
  Future<bool> saveGame(String path);

  /// Bridge fn: `load_game(path) -> Option<GoatGameState>`.
  /// Null means missing/corrupt — report it, don't retry or patch.
  Future<GoatGameState?> loadGame(String path);

  /// Bridge fn: `retire()`.
  Future<GoatGameState> retire();
}
