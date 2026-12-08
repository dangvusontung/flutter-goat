import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/dtos.dart';
import '../state/game_controller.dart';
import '../career_theme.dart';
import 'career_result_rows.dart';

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
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  CareerBanner(
                    caption: 'FINAL VERDICT',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${snap?.player_name ?? ''} retires.',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${snap?.career_seasons ?? 0} season(s) · Age ${snap?.age_years ?? '-'} · '
                          '${snap?.career_goals ?? 0} career goals in ${snap?.career_matches ?? 0}',
                        ),
                      ],
                    ),
                  ),
                  if (legacy != null) ...[
                    LegacyAxes(legacy.axes),
                    const Divider(height: 32),
                    Text(
                      'The schools deliver their verdicts',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    for (final r in legacy.rankings)
                      CareerResultRow(
                        title: r.school_name,
                        detail: r.school_tagline,
                        result: '#${r.rank}/${r.total} · ${r.score}',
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
              ),
            ),
          );
        },
      ),
    );
  }
}
