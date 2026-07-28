//! Thin wrapper crate: re-exports `goat-bridge` so cargokit builds a cdylib
//! containing the real bridge's FFI symbols. No local API surface exists —
//! the Dart bindings are generated from `goat-bridge/src/api.rs` directly.
pub use goat_bridge::*;
