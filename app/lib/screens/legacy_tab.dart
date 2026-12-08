import '../career_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/dtos.dart';
import '../state/game_controller.dart';
import 'career_result_rows.dart';

/// Legacy / Pantheon (guide §3.7): the 8 axes, the schools' (disagreeing)
/// rankings, and the peer cohort. The schools are presented disagreeing —
/// never averaged into one number.
class LegacyTab extends ConsumerWidget {
  const LegacyTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(gameControllerProvider.select((s) => s.snapshot));
    final controller = ref.read(gameControllerProvider.notifier);
    return FutureBuilder<(LegacyDto?, List<PeerDto>)>(
      key: ValueKey('${snap?.season_number}:${snap?.season_round}'),
      future: () async {
        return (await controller.getLegacy(), await controller.getPeers());
      }(),
      builder: (context, s) {
        final legacy = s.data?.$1;
        if (legacy == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final peers = s.data!.$2;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            CareerBanner(
              caption: 'LEGACY',
              child: Text(
                legacy.reputation_label,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            LegacyAxes(legacy.axes),
            const Divider(height: 32),
            Text('The schools', style: Theme.of(context).textTheme.titleMedium),
            Text(
              'They disagree. They always will.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            for (final r in legacy.rankings)
              CareerResultRow(
                title: r.school_name,
                detail: r.school_tagline,
                result: '${r.score} · #${r.rank}/${r.total}',
              ),
            const Divider(height: 32),
            Text('The cohort', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final p in peers)
              CareerResultRow(
                title: p.is_rival ? '${p.name} ⚔' : p.name,
                detail:
                    '${p.nationality} · ${p.career_goals}g in ${p.career_matches}',
                result: 'avg ${p.avg_output} · ${p.titles} titles',
              ),
          ],
        );
      },
    );
  }
}
