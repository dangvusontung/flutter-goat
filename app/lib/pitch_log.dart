import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('goat/pitch-log');

Future<void> pitchLog(
  String event, [
  Map<String, Object?> fields = const {},
]) async {
  if (!const bool.fromEnvironment('GOAT_PITCH_LOG', defaultValue: kDebugMode))
    return;
  final line = jsonEncode({
    'time': DateTime.now().toUtc().toIso8601String(),
    'event': event,
    ...fields,
  });
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      await _channel.invokeMethod<void>('append', line);
      return;
    } on MissingPluginException {
      // Widget tests have no Android host.
    } on PlatformException catch (error) {
      debugPrint('Pitch log write failed: ${error.code}');
    }
  }
  debugPrintSynchronously('GOAT_PLAY $line');
}
