import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';
import '../state/game_controller.dart';
import 'legacy_tab.dart';
import 'match_tab.dart';
import 'player_sheet_tab.dart';
import 'retirement_screen.dart';
import 'table_tab.dart';
import 'train_tab.dart';

/// Career hub (guide §2): tabbed home. Navigation and visibility are driven
/// off GoatGameState flags only — no lifecycle is inferred in widgets.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with SingleTickerProviderStateMixin {
  static const _matchTab = 2;
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 7, vsync: this);
    _tabs.addListener(() {
      // Session lock: leaving the Match tab mid-beat auto-resolves the round
      // via play_round(false) (guide §3.4 / CLIENT-IMPL §7).
      if (!_tabs.indexIsChanging && _tabs.index != _matchTab) {
        ref.read(gameControllerProvider.notifier).abandonInteractiveMatch();
      }
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final ok = await ref
        .read(gameControllerProvider.notifier)
        .saveGame(await saveSlotPath());
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ok ? 'Saved.' : 'Save failed.')));
    }
  }

  Future<void> _retire() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Retire?'),
        content: const Text('The career ends. The schools start arguing.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Not yet'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Retire'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(gameControllerProvider.notifier).retire();
    }
  }

  @override
  Widget build(BuildContext context) {
    listenForErrors(context, ref);
    final state = ref.watch(gameControllerProvider);
    final snap = state.snapshot;
    if (snap == null) {
      return const Scaffold(body: Center(child: Text('No career loaded.')));
    }
    // is_retired drives navigation — the verdict replaces the hub.
    if (snap.is_retired) {
      return const RetirementScreen();
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'S${snap.season_number} · ${snap.club_name} · ${snap.player_name}',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: 'Save',
            onPressed: state.busy ? null : _save,
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'retire') _retire();
              if (v == 'menu') {
                ref.read(gameControllerProvider.notifier).leaveCareer();
                Navigator.of(context).popUntil((r) => r.isFirst);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'retire', child: Text('Retire')),
              PopupMenuItem(value: 'menu', child: Text('Main menu')),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Player'),
            Tab(text: 'Train'),
            Tab(text: 'Match'),
            Tab(text: 'Table'),
            Tab(text: 'Legacy'),
            Tab(text: 'World'),
            Tab(text: 'Money & Life'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          PlayerSheetTab(),
          TrainTab(),
          MatchTab(),
          TableTab(),
          LegacyTab(),
          AfterBridgePlaceholder(title: 'World'),
          AfterBridgePlaceholder(title: 'Money & Life'),
        ],
      ),
    );
  }
}
