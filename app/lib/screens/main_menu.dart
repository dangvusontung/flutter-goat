import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../state/game_controller.dart';
import 'create_player.dart';
import 'home_shell.dart';

class MainMenuScreen extends ConsumerWidget {
  const MainMenuScreen({super.key});

  Future<void> _load(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(gameControllerProvider.notifier);
    final state = await controller.loadGame(await saveSlotPath());
    if (!context.mounted) return;
    if (state == null) {
      // Missing/corrupt save: report it and stay on the menu.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No save found (or the file is corrupt).'),
        ),
      );
      return;
    }
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    listenForErrors(context, ref);
    final busy = ref.watch(gameControllerProvider.select((s) => s.busy));
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('GOAT', style: Theme.of(context).textTheme.displayLarge),
            const SizedBox(height: 8),
            Text(
              'A career, argued over forever.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 40),
            FilledButton(
              onPressed: busy
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const CreatePlayerScreen(),
                      ),
                    ),
              child: const Text('New Career'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: busy ? null : () => _load(context, ref),
              child: const Text('Load Career'),
            ),
          ],
        ),
      ),
    );
  }
}
