import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/dtos.dart';
import '../state/game_controller.dart';
import 'season_end_screen.dart';

/// Match (guide §3.4): auto-play or interactive beats. The output rating is
/// shown separate from the scoreline — the app never decides outcomes, it
/// only relays the chosen index.
class MatchTab extends ConsumerStatefulWidget {
  const MatchTab({super.key});

  @override
  ConsumerState<MatchTab> createState() => _MatchTabState();
}

class _MatchTabState extends ConsumerState<MatchTab> {
  ActiveBeatDto? _beat;
  final List<String> _log = [];
  MatchResultDto? _result;

  Future<void> _autoPlay() async {
    final result =
        await ref.read(gameControllerProvider.notifier).playRoundAuto();
    if (result != null && mounted) {
      setState(() {
        _result = result;
        _log
          ..clear()
          ..addAll(result.moments);
      });
    }
  }

  Future<void> _startInteractive() async {
    final beat =
        await ref.read(gameControllerProvider.notifier).startInteractiveMatch();
    if (!mounted) return;
    if (beat == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No fixture available.')),
      );
      return;
    }
    setState(() {
      _beat = beat;
      _result = null;
      _log.clear();
    });
  }

  Future<void> _choose(int idx) async {
    final outcome =
        await ref.read(gameControllerProvider.notifier).makeBeatChoice(idx);
    if (outcome == null || !mounted) return;
    setState(() {
      _log.add(outcome.outcome_text);
      if (outcome.is_complete) {
        _beat = null;
        _result = outcome.final_result;
        if (outcome.final_result != null) {
          _log.addAll(outcome.final_result!.moments);
        }
      } else {
        _beat = outcome.next_beat;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameControllerProvider);
    final snap = state.snapshot;
    if (snap == null) return const SizedBox.shrink();

    if (snap.season_complete) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('The season is complete.'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SeasonEndScreen())),
              child: const Text('Begin season end'),
            ),
          ],
        ),
      );
    }
    if (snap.is_break_week) {
      return const Center(
          child: Text('International break — no fixture this week.'));
    }

    final nextFixture = snap.week_fixtures.where((f) => !f.played).firstOrNull;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (nextFixture != null)
          Text(
              '${nextFixture.is_home ? 'vs' : 'at'} ${nextFixture.opponent} · ${nextFixture.date}',
              style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        if (_beat == null && !state.beatSessionActive)
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: state.busy ? null : _autoPlay,
                  child: const Text('Auto-play'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: state.busy ? null : _startInteractive,
                  child: const Text('Play interactive'),
                ),
              ),
            ],
          ),
        if (_beat != null) ...[
          Text(
              'Beat ${_beat!.beat_number}/${_beat!.total_beats} · ${_beat!.minute}\'',
              style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          Text(
              '${_beat!.goals_for} – ${_beat!.goals_against} vs ${_beat!.opp_name} · '
              'Stamina ${_beat!.stamina} · Output ${_beat!.player_output}',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          Text(_beat!.setup, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          for (var i = 0; i < _beat!.choices.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: FilledButton.tonal(
                onPressed: state.busy ? null : () => _choose(i),
                child: Text(_beat!.choices[i].text),
              ),
            ),
        ],
        if (_result != null) ...[
          const Divider(height: 32),
          Text('FT ${_result!.goals_for} – ${_result!.goals_against}',
              style: Theme.of(context).textTheme.headlineSmall),
          // Output rating shown separate from the scoreline (guide §3.4).
          Text(
              'Your rating: ${_result!.player_output} ${_result!.rating_label}',
              style: Theme.of(context).textTheme.titleMedium),
        ],
        if (_log.isNotEmpty) ...[
          const Divider(height: 32),
          for (final line in _log)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text('· $line'),
            ),
        ],
      ],
    );
  }
}
