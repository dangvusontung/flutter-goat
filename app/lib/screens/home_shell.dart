import '../career_theme.dart';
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
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 7, vsync: this);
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
    return PopScope(
      canPop: !state.beatSessionActive && !state.busy,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !state.beatSessionActive,
          toolbarHeight: 56,
          titleSpacing: 4,
          title: Text(
            'Season ${snap.season_number}  /  ${snap.club_name}',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Lilita',
              fontFamilyFallback: ['Nunito'],
              fontWeight: FontWeight.w400,
              fontSize: 19,
              color: Color(0xffffdc9d),
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.save_outlined),
              tooltip: 'Save',
              onPressed: state.busy || state.beatSessionActive ? null : _save,
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.pause_circle_outline),
              tooltip: "Career menu",
              enabled: !state.busy && !state.beatSessionActive,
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
        ),
        bottomNavigationBar: _Dock(_tabs),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: TabBarView(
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
          ),
        ),
      ),
    );
  }
}

class _Dock extends StatelessWidget {
  const _Dock(this.tabs);
  final TabController tabs;
  static const labels = [
    'Player',
    'Train',
    'Match',
    'Table',
    'Legacy',
    'World',
    'Money & Life',
  ];
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: ListenableBuilder(
      listenable: tabs,
      builder: (context, _) => Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 660),
          child: Row(
            children: [
              for (var i = 0; i < 5; i++) Expanded(child: _item(context, i)),
            ],
          ),
        ),
      ),
    ),
  );
  Widget _item(BuildContext context, int i) {
    final more = i == 4;
    final active = more ? tabs.index >= 4 : tabs.index == i;
    final color = active ? const Color(0xffffdc9d) : const Color(0xffcbc2df);
    final label = more ? (active ? labels[tabs.index] : 'More') : labels[i];
    return Semantics(
      selected: active,
      button: true,
      child: InkWell(
        onTap: () async {
          if (!more) {
            tabs.animateTo(i);
            return;
          }
          final index = await showModalBottomSheet<int>(
            context: context,
            builder: (ctx) => SafeArea(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var j = 4; j < labels.length; j++)
                      ListTile(
                        leading: Image.asset(
                          'assets/career/tab_${labels[j].split(' ').first.toLowerCase()}.png',
                          width: 28,
                          color: coral,
                        ),
                        title: Text(labels[j]),
                        onTap: () => Navigator.pop(ctx, j),
                      ),
                  ],
                ),
              ),
            ),
          );
          if (index != null && context.mounted) tabs.animateTo(index);
        },
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          padding: const EdgeInsets.fromLTRB(2, 8, 2, 7),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: active ? color : line, width: 2),
            ),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [active ? const Color(0xff73404e) : panel, ink],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (more)
                Icon(Icons.more_horiz, color: color, size: 30)
              else
                Image.asset(
                  'assets/career/tab_${label.toLowerCase()}.png',
                  width: 30,
                  height: 30,
                  color: color,
                  excludeFromSemantics: true,
                ),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Lilita',
                  fontWeight: FontWeight.w400,
                  fontSize: 14,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
