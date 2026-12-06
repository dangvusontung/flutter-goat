import '../career_theme.dart';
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
  final _name = TextEditingController();
  final _nameKey = GlobalKey<FormFieldState<String>>();
  final _nameFocus = FocusNode();
  int _position = 0;
  int? _clubId;
  int _role = -1;
  late Future<(List<ClubDto>, List<CreationRole>)> _options = _load();

  Future<(List<ClubDto>, List<CreationRole>)> _load() async {
    final controller = ref.read(gameControllerProvider.notifier);
    return (
      await controller.listClubs(_seed),
      await controller.listRolesForCreation(),
    );
  }

  late int _seed = Random().nextInt(1 << 30);

  @override
  void dispose() {
    _nameFocus.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_name.text.trim().isEmpty) {
      _nameKey.currentState?.validate();
      _nameFocus.requestFocus();
      return;
    }
    final controller = ref.read(gameControllerProvider.notifier);
    // lifestyle arg is ignored by the core (FFI compat) — pass 1.
    await controller.newGame(
      _name.text.trim(),
      _position,
      _clubId!,
      _seed,
      lifestyle: 1,
      primaryRole: _role < 0 ? null : _role,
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
      body: FutureBuilder<(List<ClubDto>, List<CreationRole>)>(
        future: _options,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError || snap.data!.$1.isEmpty || snap.data!.$2.isEmpty) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() {
                  _options = _load();
                }),
                child: const Text('Could not load career options. Retry'),
              ),
            );
          }
          final (clubs, roles) = snap.data!;
          _clubId ??= clubs.first.club_id;
          return ListView(
            padding: EdgeInsets.symmetric(
              vertical: 20,
              horizontal: max(
                20.0,
                (MediaQuery.sizeOf(context).width - 520) / 2,
              ),
            ),
            children: [
              CareerBanner(
                caption: 'NEW CAREER',
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _name,
                  builder: (context, name, _) => Text(
                    '${name.text.trim().isEmpty ? "Player" : name.text}  ·  ${kPositions[_position]}',
                    style: Theme.of(context).textTheme.titleLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              TextFormField(
                key: _nameKey,
                focusNode: _nameFocus,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'Enter a player name' : null,
                controller: _name,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.person_outline),
                  labelText: 'Name',
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                isExpanded: true,
                isDense: false,
                initialValue: _position,
                decoration: const InputDecoration(labelText: 'Position'),
                items: [
                  for (var i = 0; i < kPositions.length; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Row(
                        children: [
                          ColorFiltered(
                            colorFilter: careerArt,
                            child: Image.asset(
                              'assets/career/pos_${kPositions[i]}.png',
                              width: 36,
                              height: 36,
                              excludeFromSemantics: true,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${kPositions[i]}  ·  ${_positions[i]}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _position = v ?? 0),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _role,
                decoration: const InputDecoration(labelText: 'Primary role'),
                items: [
                  const DropdownMenuItem(value: -1, child: Text('Automatic')),
                  for (final role in roles)
                    DropdownMenuItem(value: role.id, child: Text(role.name)),
                ],
                onChanged: (v) => setState(() => _role = v ?? -1),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                isExpanded: true,
                initialValue: _clubId,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.shield_outlined),
                  labelText: 'Club',
                ),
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
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            _seed = Random().nextInt(1 << 30);
                            _clubId = null;
                            _options = _load();
                          }),
                    icon: const Icon(Icons.casino),
                    label: const Text('Re-roll'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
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

const _positions = [
  'Striker',
  'Winger',
  'Wide midfielder',
  'Attacking midfielder',
  'Central midfielder',
  'Defensive midfielder',
  'Full-back',
  'Centre-back',
];
