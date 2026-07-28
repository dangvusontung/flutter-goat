/// In-memory fallback used on web (no dart:io). Saves live for the session.
final Map<String, String> _memorySaves = {};

Future<void> persistenceWrite(String path, String contents) async {
  _memorySaves[path] = contents;
}

Future<String?> persistenceRead(String path) async => _memorySaves[path];
