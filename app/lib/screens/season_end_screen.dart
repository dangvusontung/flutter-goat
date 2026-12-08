import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/dtos.dart';
import '../state/game_controller.dart';
import '../career_theme.dart';
import 'career_result_rows.dart';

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
  bool _advancing = false;

  GameController get _controller => ref.read(gameControllerProvider.notifier);

  Future<void> _advance() async {
    if (_advancing) return;
    setState(() => _advancing = true);
    final controller = _controller;
    try {
      switch (_step) {
        case 0:
          await controller.applySeasonEnd();
          if (!mounted || ref.read(gameControllerProvider).error != null) {
            return;
          }
          _awards = await controller.getSeasonAwards();
        case 1:
          _legacy = await controller.getLegacy();
        case 2:
          _offers = await controller.getTransferOffers();
          _decided = _offers!.isEmpty;
        case 4:
          await controller.startNextSeason();
          if (mounted && ref.read(gameControllerProvider).error == null) {
            Navigator.of(context).pop();
          }
          return;
      }
      if (mounted) setState(() => _step++);
    } finally {
      if (mounted) setState(() => _advancing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameControllerProvider);
    final snap = state.snapshot;
    final retired = snap?.is_retired ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('Season End')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: ListView(
              key: ValueKey(_step),
              padding: const EdgeInsets.all(16),
              children: [
                CareerBanner(
                  caption: 'STEP ${_step + 1} OF 5',
                  child: Text(
                    const [
                      'Season review',
                      'Awards night',
                      'Legacy',
                      'Contract and transfer',
                      'Next season',
                    ][_step],
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                LinearProgressIndicator(value: (_step + 1) / 5),
                const SizedBox(height: 16),
                _stepBody(snap),
                const SizedBox(height: 16),
                if (state.error != null)
                  Text(
                    state.error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (_step != 3 || _decided || retired)
                  FilledButton(
                    onPressed: state.busy || _advancing
                        ? null
                        : (retired && _step >= 3
                              ? () => Navigator.of(context).pop()
                              : _advance),
                    child: Text(switch (_step) {
                      0 => 'Settle the season',
                      1 => 'How the schools see it',
                      2 => 'Contract and transfer',
                      3 => retired ? 'The end' : 'Onward',
                      _ => 'Start next season',
                    }),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepBody(GoatGameState? snap) {
    switch (_step) {
      case 0:
        return const Text(
          'The season settles: legacy, reputation, and every peer in the '
          'world ticks forward at once.',
        );
      case 1:
        if (_awards == null || _awards!.isEmpty) {
          return const Text('No awards to display.');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final a in _awards!)
              CareerResultRow(
                title: a.award_name,
                detail: a.runner_up.isEmpty
                    ? 'You scored ${a.pc_score}'
                    : 'Runner-up: ${a.runner_up} · You scored ${a.pc_score}',
                result: a.pc_won ? '${a.winner_name} 🏆' : a.winner_name,
                highlight: a.pc_won,
              ),
          ],
        );
      case 2:
        if (_legacy == null) {
          return const Text('The schools’ rankings are unavailable.');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final r in _legacy!.rankings)
              CareerResultRow(
                title: r.school_name,
                detail: r.school_tagline,
                result: '${r.score} · #${r.rank}/${r.total}',
              ),
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('They disagree. That is the point.'),
            ),
          ],
        );
      case 3:
        final state = ref.watch(gameControllerProvider);
        if (snap?.is_retired == true) {
          return const Text('There is no next season. Only the verdict.');
        }
        if (_offers!.isEmpty) {
          return const Text('No offers. The club expects you to stay.');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final o in _offers!)
              CareerResultRow(
                title: o.club_name,
                detail:
                    '${o.div_name} · Strength ${o.strength} · ${_wageLabel(o.wage)}/yr · ${o.length} seasons',
                action: FilledButton.tonal(
                  onPressed: state.busy || _decided
                      ? null
                      : () async {
                          await _controller.acceptTransfer(
                            o.club_id,
                            o.wage,
                            o.length,
                          );
                          if (mounted &&
                              ref.read(gameControllerProvider).error == null) {
                            setState(() => _decided = true);
                          }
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
                      if (!mounted ||
                          ref.read(gameControllerProvider).error != null) {
                        return;
                      }
                      _offers = await _controller.getTransferOffers();
                      if (mounted) setState(() => _decided = _offers!.isEmpty);
                    },
              child: const Text('Agitate for a move'),
            ),
            TextButton(
              onPressed: state.busy || _decided
                  ? null
                  : () => setState(() => _decided = true),
              child: const Text('Stay put'),
            ),
          ],
        );
      default:
        return Text(
          snap?.is_retired == true
              ? 'There is no next season. Only the verdict.'
              : 'Wages collected. A new season begins.',
        );
    }
  }

  static String _wageLabel(int annual) {
    // Display formatting only — never feeds back into the core.
    if (annual >= 1000000) return '£${(annual / 1000000).toStringAsFixed(1)}M';
    if (annual >= 1000) return '£${(annual / 1000).round()}k';
    return '£$annual';
  }
}
