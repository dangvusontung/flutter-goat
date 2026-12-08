# GOAT — Flutter renderer

A Flutter app for the GOAT career life-sim, built per `../FLUTTER-APP-GUIDE.md`.
It is a **dumb renderer**: zero game logic in Dart. Everything game-related
lives behind the `BridgeApi` seam (`lib/bridge/bridge_api.dart`), which has two
implementations:

- **`FrbBridge`** (`lib/bridge/frb_bridge.dart`) — the real core. Forwards to
  the flutter_rust_bridge bindings generated from the `goat-bridge` crate in
  the sibling Rust checkout referenced in `rust/Cargo.toml`. Field-copy mapping only. Default on
  every platform except web.
- **`MockBridge`** (`lib/bridge/mock_bridge.dart`) — deterministic in-memory
  stand-in. Default on web (the native library can't load there) and used by
  most tests via `bridgeProvider.overrideWithValue(MockBridge())`.

The first Create Player step lets the player filter by continent and search 254 countries and territories (249 ISO 3166-1 entries plus England, Scotland, Wales, Northern Ireland and Kosovo) or use the starting club country. Flags appear beside country names in the form. The selected nationality is stored in the career save.

## Run

```sh
flutter pub get
flutter run -d <android-device-or-emulator>   # real bridge (FrbBridge)
flutter run -d chrome                         # web (MockBridge)
flutter test                                  # unit tests + real-bridge .so test
flutter analyze
```

### Android

The Rust crate is compiled by **cargokit** during the Flutter build (via the
`rust_builder` plugin wired up by `flutter_rust_bridge_codegen integrate`).
The crate compiled is `app/rust/` — a thin wrapper with a path dependency on
`goat-mobile-core/crates/goat-bridge` (which emits the cdylib with all FFI symbols).
First build takes several minutes (cargo + NDK). Requirements: Android SDK +
NDK, `cargo`, and the Rust `*-linux-android` targets.

To install a debug build alongside an existing signed copy, run the following from `app/`. The separate application ID gives GOAT Preview its own save data.

```sh
ORG_GRADLE_PROJECT_goatPreview=true flutter build apk --debug --target-platform android-arm64
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

### The real-bridge host test

`test/frb_bridge_test.dart` loads the compiled core directly on the host VM:

```sh
cd app
cargo build --locked --manifest-path rust/Cargo.toml
flutter test test/frb_bridge_test.dart
```

It calls `RustLib.init(externalLibrary: ExternalLibrary.open(
'rust/target/debug/libgoat_bridge.so'))` and exercises
load-beat-library → new game → train → auto-play → table against the real
Rust core. Rebuild the `.so` whenever the core changes.

## Regenerating the Dart bindings

Build and regenerate against the sibling `goat-mobile-core` checkout on branch `codex/player-nationality` (based on `5522cfd`).

Toolchain: `flutter_rust_bridge_codegen` **2.9.0** (matches the crate's
pinned `flutter_rust_bridge = "=2.9.0"`).

```sh
cd app
flutter_rust_bridge_codegen generate \
  --rust-input crate::api \
  --rust-root ../../goat-mobile-core/crates/goat-bridge \
  --dart-output lib/src/rust
```

(The same paths are recorded in `flutter_rust_bridge.yaml`.)

⚠️ **`frb_generated.rs` in the goat-rust repo is field-locked codegen.** The
bridge surface is owned by goat-rust: DTO/API changes must originate there
(`crates/goat-bridge/src/api.rs`) and be regenerated there. Never edit the
generated files from the app side; after regenerating, check
`git -C ../../goat-mobile-core status` is clean (matching codegen
versions make it a no-op).

## Layout

- `lib/bridge/` — the seam: `dtos.dart` (snake_case DTOs mirroring CLIENT-IMPL
  §5 exactly), `bridge_api.dart` (abstract class; each method documents the
  snake_case bridge fn it wraps), `frb_bridge.dart` (real bindings),
  `mock_bridge.dart` (stand-in core), `persistence*.dart` (mock save/load IO,
  conditional for web).
- `lib/src/rust/` — generated frb bindings (do not edit).
- `lib/state/game_controller.dart` — Riverpod `GameController`: owns the
  latest `GoatGameState` snapshot (treated as the only truth), serializes
  bridge calls (one in flight; buttons disable while busy), enforces the
  interactive-match session lock.
- `lib/screens/` — main menu, create player, home shell tabs (Player, Train,
  Match, Table, Legacy + [AFTER BRIDGE] placeholders for World / Money &
  Life), season-end flow (mandatory order), retirement/final verdict.
- `rust/` — thin wrapper crate around `goat-bridge` (local path dependency,
  cdylib); `rust_builder/` — cargokit glue (generated, do not edit).
- `assets/beats.json` — the real beat library, copied verbatim from
  `goat-rust/beats.json` (schema: `{"situations", "choices", "outcomes"}`),
  loaded once at boot via `loadBeatLibrary`. The online beat-update flow
  (`main.dart`) is offline-first: boot prefers a validated cache, and a
  background fetch (only when `--dart-define=BEATS_URL=…` is set) validates
  and caches a newer library for the next boot — never blocking play.

## Notes

- `RustLib.init()` runs in `main.dart` on non-web platforms only; web and
  widget/unit tests never touch it.
- `GoatGameState.rounds_per_season` comes from the core (currently 38 after
  the world-genesis scale-up — CLIENT-IMPL's "always 22" is stale). The app
  never hardcodes it.

Trong menu chính, mở **Tập luyện · Sân 2D** và chạm biểu tượng vị trí cầu thủ. Chọn **3 đánh 2 · Phòng ngự** để áp sát bóng hoặc lùi thủ ép góc. Hai mục **Công gặp áp sát** và **Công gặp ép góc** phát lại cùng thế bóng từ phía cầu thủ chạy cánh. Chạm đồng đội để chuyền ngắn hoặc chạm vào khoảng trống để chọn điểm hẹn. Nút ↻ tập lại với cùng seed. Biểu tượng đội hình điều chỉnh tương quan chỉ số hai bên.

### 11v11 preview

On the pitch screen, select **Match options → 11v11 preview**. The screen plays bounded batches through stoppages and both halves. Match history reopens the full-time statistics, All Actions and Highlights after an app restart. The legacy pitch and interactive career Match remain available.

In Training, select **Số 6 · Mất bóng ở trung lộ** for the central-turnover exercise. Pause at the holding midfielder’s decision, switch team perspective, then compare holding and running beyond using Undo. The report history excludes training.

During preview playback, choose **Match options → Pause for substitution**. At the next available restart, select a player, choose their replacement and resume playback.

### Live pitch diagnostics

From the app directory, run `tool/pitch-log SERIAL | tee /tmp/goat-play.jsonl` while playing on a USB-connected Android device. The reader follows the private Android JSONL file across rotation. The app retains the current file and one previous file of approximately 1 MiB each. Stop with Ctrl+C. The debug preview enables these events by default. Use the session and sequence numbers to match each pick request, bridge reply and first Flutter post-frame callback. The elapsed time ends at that callback. Match incident ticks identify where to look in a replay. Slow continuations, decisions, errors and cursor recovery are also logged.

The 2D match menu shows real playback time. Players and the ball run at standard speed. Each second of active play advances the match clock by 30 seconds, so a regulation half lasts 90 seconds. This short format simulates fewer actions than the full-length reference fixture. Added time, loading, pauses and waiting for a decision extend elapsed wall time. Training sessions stop after 90 seconds of active playback or at the drill’s earlier natural end.

On the mobile pitch, select “Dâng hàng thủ bẫy việt vị” at a defensive decision to push the back line forward. An awarded goal displays “GOAL” over the pitch during the celebration. Playback continues automatically.

At a ball decision, tap an eligible teammate and tap the on-field button for a pass into stride. Swipe in any direction and release for a through ball when a lane is available. Tapping open space places a yellow marker at the meeting point and opens the available actions beside it. Tap an action to commit or tap the marker to cancel. During a swipe the action label follows the gesture on the pitch.
