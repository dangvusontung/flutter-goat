import 'pitch_log.dart';
import 'career_theme.dart';
import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'bridge/persistence.dart';
import 'screens/main_menu.dart';
import 'src/rust/frb_generated.dart';
import 'state/game_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(pitchLog('app_start'));
  // The native library only exists off-web; web/tests run the MockBridge
  // (tests override bridgeProvider and never call RustLib.init).
  if (!kIsWeb) {
    await RustLib.init();
  }
  runApp(const ProviderScope(child: GoatApp()));
}

class GoatApp extends StatelessWidget {
  const GoatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GOAT',
      debugShowCheckedModeBanner: false,
      theme: careerTheme(),
      // Native matches generate live situations from the career seed.
      home: kIsWeb ? const BootScreen() : const MainMenuScreen(),
    );
  }
}

/// Boot: load the beat library once, before any match (guide §1a/§2).
/// Offline-first: the bundled asset is the baseline; the bridge has its own
/// embedded fallback, so a failure here never blocks play.
class BootScreen extends ConsumerStatefulWidget {
  const BootScreen({super.key});

  @override
  ConsumerState<BootScreen> createState() => _BootScreenState();
}

class _BootScreenState extends ConsumerState<BootScreen> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final controller = ref.read(gameControllerProvider.notifier);
    try {
      // Prefer a cached online update if present, else the bundled asset
      // (guide §1a). A cache that fails to parse falls back to the bundle.
      // No BEATS_URL → no update can ever have been cached, so skip the
      // cache read entirely (also keeps boot off path_provider, which
      // widget tests don't mock).
      final json = beatsUrl.isEmpty
          ? await rootBundle.loadString('assets/beats.json')
          : await _readCachedBeats() ??
                await rootBundle.loadString('assets/beats.json');
      final ok = await controller.loadBeatLibrary(json);
      if (!ok) {
        // Never ship a broken library: fall back to the bundled asset.
        await controller.loadBeatLibrary(
          await rootBundle.loadString('assets/beats.json'),
        );
      }
    } catch (_) {
      // Asset missing/unreadable: the bridge's embedded beats still apply.
    }
    // Background content refresh (guide §1a, source 3): never blocks boot; a
    // validated update is cached and takes effect on the next boot.
    unawaited(_checkForBeatUpdate(controller));
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainMenuScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

/// One save slot in the app documents directory (guide §3.8). On platforms
/// without a documents directory (web), falls back to a plain name — the
/// mock bridge keeps those saves in memory for the session.
Future<String> saveSlotPath() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/goat_save_1.json';
  } catch (_) {
    return 'goat_save_1.json';
  }
}

/// Online beat-update endpoint (guide §1a, source 3). Empty by default: the
/// game is offline-first and ships the full library as an asset, so no URL
/// is required to play. Set one with `--dart-define=BEATS_URL=https://…`
/// when a CDN exists.
const String beatsUrl = String.fromEnvironment('BEATS_URL');

/// Cache location for a downloaded beat library, next to the save slot.
Future<String> beatCachePath() async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/beats_cache.json';
  } catch (_) {
    return 'beats_cache.json';
  }
}

Future<String?> _readCachedBeats() async {
  try {
    return await persistenceRead(await beatCachePath());
  } catch (_) {
    return null;
  }
}

/// Fetch a newer beats.json in the background, validate it through the
/// bridge, and cache it for the *next* boot. Any failure keeps the current
/// library — online refresh is a content update, never a requirement.
Future<void> _checkForBeatUpdate(GameController controller) async {
  if (beatsUrl.isEmpty) return;
  try {
    final res = await http
        .get(Uri.parse(beatsUrl))
        .timeout(const Duration(seconds: 5));
    if (res.statusCode == 200 && await controller.loadBeatLibrary(res.body)) {
      // Validated by the bridge parsing it; the cache wins on next boot.
      await persistenceWrite(await beatCachePath(), res.body);
    }
  } catch (_) {
    // Offline / failure → keep the current library, no-op.
  }
}

/// Shows controller errors as snackbars. Call from a Consumer's build.
void listenForErrors(BuildContext context, WidgetRef ref) {
  ref.listen(gameControllerProvider.select((s) => s.error), (_, error) {
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
  });
}

/// Placeholder body for [AFTER BRIDGE] tabs (guide §3.9/§3.10).
class AfterBridgePlaceholder extends StatelessWidget {
  final String title;
  const AfterBridgePlaceholder({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        '$title\n\nComing after the bridge refresh.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }
}
