import 'dart:io';

Future<void> persistenceWrite(String path, String contents) async {
  await File(path).writeAsString(contents);
}

Future<String?> persistenceRead(String path) async {
  final f = File(path);
  if (!f.existsSync()) return null;
  return f.readAsString();
}
