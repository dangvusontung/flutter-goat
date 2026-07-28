# GOAT — Flutter renderer

A Flutter app for the GOAT career life-sim, built per `../FLUTTER-APP-GUIDE.md`.
It is a **dumb renderer**: zero game logic in Dart. Everything game-related
lives behind the `BridgeApi` seam (`lib/bridge/bridge_api.dart`), which has two
implementations:

- **`FrbBridge`** (`lib/bridge/frb_bridge.dart`) — the real core. Forwards to
  the flutter_rust_bridge bindings generated from the `goat-bridge` crate in
  the `goat-rust` repo (`../..` relative to this directory's parent, i.e.
  `/home/tungdvs/projects/goat-rust`). Field-copy mapping only. Default on
  every platform except web.
- **`MockBridge`** (`lib/bridge/mock_bridge.dart`) — deterministic in-memory
  stand-in. Default on web (the native library can't load there) and used by
  most tests via `bridgeProvider.overrideWithValue(MockBridge())`.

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
`goat-rust/crates/goat-bridge` (which emits the cdylib with all FFI symbols).
First build takes several minutes (cargo + NDK). Requirements: Android SDK +
NDK, `cargo`, and the Rust `*-linux-android` targets.

### The real-bridge host test

`test/frb_bridge_test.dart` loads the compiled core directly on the host VM:

```sh
cd /home/tungdvs/projects/goat-rust && cargo build -p goat-bridge
cd - && flutter test test/frb_bridge_test.dart
```

It calls `RustLib.init(externalLibrary: ExternalLibrary.open(
'…/goat-rust/target/debug/libgoat_bridge.so'))` and exercises
load-beat-library → new game → train → auto-play → table against the real
Rust core. Rebuild the `.so` whenever the core changes.

## Regenerating the Dart bindings

Toolchain: `flutter_rust_bridge_codegen` **2.12.0** (matches the crate's
pinned `flutter_rust_bridge = "=2.12.0"`).

```sh
cd app
flutter_rust_bridge_codegen generate \
  --rust-input crate::api \
  --rust-root /home/tungdvs/projects/goat-rust/crates/goat-bridge \
  --dart-output lib/src/rust
```

(The same paths are recorded in `flutter_rust_bridge.yaml`.)

⚠️ **`frb_generated.rs` in the goat-rust repo is field-locked codegen.** The
bridge surface is owned by goat-rust: DTO/API changes must originate there
(`crates/goat-bridge/src/api.rs`) and be regenerated there. Never edit the
generated files from the app side; after regenerating, check
`git -C /home/tungdvs/projects/goat-rust status` is clean (matching codegen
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
- `rust/` — thin wrapper crate around `goat-bridge` (path dependency,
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
