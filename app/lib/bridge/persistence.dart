/// File persistence for save_game/load_game, conditional because dart:io is
/// unavailable on web. IO platforms read/write real files; web keeps saves
/// in an in-memory map (good enough until the real bridge lands).
library;

export 'persistence_stub.dart' if (dart.library.io) 'persistence_io.dart';
