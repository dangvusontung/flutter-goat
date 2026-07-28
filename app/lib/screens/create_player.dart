import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/dtos.dart';
import '../main.dart';
import '../state/game_controller.dart';
import 'home_shell.dart';

/// Create Player (guide §3.1): name, position (u8 0-7), club from list_clubs,
/// optional seed with re-roll. No nationality picker (derived from club) and
/// no lifestyle picker (lifestyle is emergent; we pass 1).
class CreatePlayerScreen extends ConsumerStatefulWidget {
  const CreatePlayerScreen({super.key});

  @override
  ConsumerState<CreatePlayerScreen> createState() => _CreatePlayerState();
}

class _CreatePlayerState extends ConsumerState<CreatePlayerScreen> {
  final _name = TextEditingController(text: 'New Prospect');
  int _position = 0;
  int? _clubId;
  late int _seed = Random().nextInt(1 << 30);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final controller = ref.read(gameControllerProvider.notifier);
    // lifestyle arg is ignored by the core (FFI compat) — pass 1.
    await controller.newGame(
      _name.text.trim().isEmpty ? 'New Prospect' : _name.text.trim(),
      _position,
      _clubId!,
      _seed,
      lifestyle: 1,
    );
    if (!mounted) return;
    if (ref.read(gameControllerProvider).snapshot != null) {
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
    }
  }

  @override
  Widget build(BuildContext context) {
    listenForErrors(context, ref);
    final busy = ref.watch(gameControllerProvider.select((s) => s.busy));
    return Scaffold(
      appBar: AppBar(title: const Text('Create Player')),
      body: FutureBuilder<List<ClubDto>>(
        future: ref.read(gameControllerProvider.notifier).listClubs(),
        builder: (context, snap) {
          final clubs = snap.data;
          if (clubs == null) {
            return const Center(child: CircularProgressIndicator());
          }
          _clubId ??= clubs.first.club_id;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: _position,
                decoration: const InputDecoration(labelText: 'Position'),
                items: [
                  for (var i = 0; i < kPositions.length; i++)
                    DropdownMenuItem(value: i, child: Text(kPositions[i])),
                ],
                onChanged: (v) => setState(() => _position = v ?? 0),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: _clubId,
                decoration: const InputDecoration(labelText: 'Club'),
                items: [
                  for (final c in clubs)
                    DropdownMenuItem(
                      value: c.club_id,
                      child: Text('${c.name} (${c.div_name}) — ${c.strength}'),
                    ),
                ],
                onChanged: (v) => setState(() => _clubId = v),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: Text('Seed: $_seed')),
                  TextButton.icon(
                    // Re-rolling the seed re-rolls the world AND the talent.
                    onPressed: () =>
                        setState(() => _seed = Random().nextInt(1 << 30)),
                    icon: const Icon(Icons.casino),
                    label: const Text('Re-roll'),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: busy ? null : _start,
                child: const Text('Begin Career'),
              ),
            ],
          );
        },
      ),
    );
  }
}
