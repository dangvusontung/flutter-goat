import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/dtos.dart';
import '../state/game_controller.dart';

/// Season End flow (guide §3.6) — a guided sequence in the MANDATORY order:
/// 1. apply_season_end  2. get_season_awards  3. legacy delta
/// 4. contract/transfer  5. start_next_season.
class SeasonEndScreen extends ConsumerStatefulWidget {
  const SeasonEndScreen({super.key});

  @override
  ConsumerState<SeasonEndScreen> createState() => _SeasonEndState();
}

class _SeasonEndState extends ConsumerState<SeasonEndScreen> {
  int _step = 0;
  List<AwardDto>? _awards;
  LegacyDto? _legacy;
  List<TransferOfferDto>? _offers;
  bool _decided = false;

  GameController get _controller => ref.read(gameControllerProvider.notifier);

  Future<void> _advance() async {
    switch (_step) {
      case 0: // 1. settle the season
        await _controller.applySeasonEnd();
      case 1: // 2. awards night
        _awards ??= await _controller.getSeasonAwards();
      case 2: // 3. legacy delta
        _legacy ??= await _controller.getLegacy();
      case 3: // 4. contract / transfer
        _offers ??= await _controller.getTransferOffers();
        if (_offers!.isEmpty) _decided = true;
      case 4: // 5. a new season begins
        await _controller.startNextSeason();
        if (mounted) Navigator.of(context).pop();
        return;
    }
    if (mounted) setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameControllerProvider);
    final snap = state.snapshot;
    final retired = snap?.is_retired ?? false;
    return Scaffold(
      appBar: AppBar(title: Text('Season End — step ${_step + 1} of 5')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(value: (_step + 1) / 5),
            const SizedBox(height: 24),
            Expanded(child: _stepBody(snap)),
            const SizedBox(height: 16),
            if (_step != 3 || _decided)
              FilledButton(
                onPressed: state.busy
                    ? null
                    : (retired && _step >= 3
                        ? () => Navigator.of(context).pop()
                        : _advance),
                child: Text(switch (_step) {
                  0 => 'Settle the season',
                  1 => 'Awards night',
                  2 => 'How the schools see it',
                  3 => retired ? 'The end' : 'Onward',
                  _ => 'Start next season',
                }),
              ),
          ],
        ),
      ),
    );
  }

  Widget _stepBody(GoatGameState? snap) {
    switch (_step) {
      case 0:
        return const Text(
            'The season settles: legacy, reputation, and every peer in the '
            'world ticks forward at once.');
      case 1:
        if (_awards == null) return const Text('Awards night awaits.');
        return ListView(children: [
          for (final a in _awards!)
            ListTile(
              title: Text(a.award_name),
              subtitle: Text(a.runner_up.isEmpty
                  ? 'You scored ${a.pc_score}'
                  : 'Runner-up: ${a.runner_up} · You scored ${a.pc_score}'),
              trailing: Text(
                a.pc_won ? '${a.winner_name} 🏆' : a.winner_name,
                style: a.pc_won
                    ? TextStyle(color: Theme.of(context).colorScheme.primary)
                    : null,
              ),
            ),
        ]);
      case 2:
        if (_legacy == null) return const Text('The schools deliberate.');
        return ListView(children: [
          for (final r in _legacy!.rankings)
            ListTile(
              title: Text(r.school_name),
              subtitle: Text(r.school_tagline),
              trailing: Text('${r.score} · #${r.rank}/${r.total}'),
            ),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('They disagree. That is the point.'),
          ),
        ]);
      case 3:
        final state = ref.watch(gameControllerProvider);
        if (_offers == null) return const Text('Your phone rings.');
        if (_offers!.isEmpty) {
          return const Text('No offers. The club expects you to stay.');
        }
        return ListView(children: [
          for (final o in _offers!)
            ListTile(
              title: Text(o.club_name),
              subtitle: Text(
                  '${o.div_name} · Strength ${o.strength} · ${_wageLabel(o.wage)}/yr · ${o.length} seasons'),
              trailing: FilledButton.tonal(
                onPressed: state.busy || _decided
                    ? null
                    : () async {
                        await _controller.acceptTransfer(
                            o.club_id, o.wage, o.length);
                        if (mounted) setState(() => _decided = true);
                      },
                child: const Text('Accept'),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: state.busy || _decided
                ? null
                : () async {
                    await _controller.agitateForTransfer();
                    _offers = await _controller.getTransferOffers();
                    if (mounted) setState(() {});
                  },
            child: const Text('Agitate for a move'),
          ),
          TextButton(
            onPressed: () => setState(() => _decided = true),
            child: const Text('Stay put'),
          ),
        ]);
      default:
        return Text(snap?.is_retired == true
            ? 'There is no next season. Only the verdict.'
            : 'Wages collected. A new season begins.');
    }
  }

  static String _wageLabel(int annual) {
    // Display formatting only — never feeds back into the core.
    if (annual >= 1000000) return '£${(annual / 1000000).toStringAsFixed(1)}M';
    if (annual >= 1000) return '£${(annual / 1000).round()}k';
    return '£$annual';
  }
}
