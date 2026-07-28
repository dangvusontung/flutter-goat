import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/dtos.dart';
import '../state/game_controller.dart';

/// Retirement → Final Verdict (guide §3.11): career retrospective, then the
/// schools' final, disagreeing placements. No win screen — the debate is
/// the ending.
class RetirementScreen extends ConsumerWidget {
  const RetirementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(gameControllerProvider.select((s) => s.snapshot));
    final controller = ref.read(gameControllerProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('The Final Verdict')),
      body: FutureBuilder<LegacyDto?>(
        future: controller.getLegacy(),
        builder: (context, s) {
          final legacy = s.data;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('${snap?.player_name ?? ''} retires.',
                  style: Theme.of(context).textTheme.headlineSmall),
              Text(
                  '${snap?.career_seasons ?? 0} season(s) · Age ${snap?.age_years ?? '-'} · '
                  '${snap?.career_goals ?? 0} career goals in ${snap?.career_matches ?? 0}'),
              const Divider(height: 32),
              if (legacy != null) ...[
                for (final a in legacy.axes)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      SizedBox(width: 110, child: Text(a.name)),
                      Expanded(
                          child: LinearProgressIndicator(
                              value: a.value / 100, minHeight: 8)),
                      SizedBox(width: 40, child: Text(' ${a.value}')),
                    ]),
                  ),
                const Divider(height: 32),
                Text('The schools deliver their verdicts',
                    style: Theme.of(context).textTheme.titleMedium),
                for (final r in legacy.rankings)
                  ListTile(
                    dense: true,
                    title: Text(r.school_name),
                    subtitle: Text(r.school_tagline),
                    trailing: Text('#${r.rank}/${r.total} · ${r.score}',
                        style: Theme.of(context).textTheme.titleLarge),
                  ),
                const SizedBox(height: 16),
                Text(
                  'They will never agree. That is the ending.',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ] else
                const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: () {
                  ref.read(gameControllerProvider.notifier).leaveCareer();
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
                child: const Text('Main menu'),
              ),
            ],
          );
        },
      ),
    );
  }
}
