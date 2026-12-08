import '../career_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'career_label.dart';
import '../bridge/dtos.dart';
import '../state/game_controller.dart';
import 'season_end_screen.dart';

/// Week Loop / Train (guide §3.3) — the heartbeat. Manage-by-exception:
/// quiet weeks are one tap; last_events renders as a digest after advancing.
class TrainTab extends ConsumerStatefulWidget {
  const TrainTab({super.key});

  @override
  ConsumerState<TrainTab> createState() => _TrainTabState();
}

class _TrainTabState extends ConsumerState<TrainTab> {
  Set<int> _routine = {0, 1};
  int _intensity = 1; // 0=Light 1=Normal 2=Heavy
  bool _routineLoaded = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(gameControllerProvider);
    final snap = state.snapshot;
    if (snap == null) return const SizedBox.shrink();
    final controller = ref.read(gameControllerProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CareerBanner(
          caption: 'TRAINING GROUND',
          actionArt: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                snap.calendar_week_label,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (snap.is_break_week)
                const CareerLabel(
                  'rest',
                  Text('International break — no fixture this week.'),
                ),
              for (final f in snap.week_fixtures)
                Text(
                  'Fixture: ${f.is_home ? 'vs' : 'at'} ${f.opponent} '
                  '(str ${f.opp_strength}) · ${f.date}',
                ),
              const SizedBox(height: 8),
              Text(
                'Energy ${snap.energy} · Training ${snap.week_training_done ? 'done' : 'not done'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Routine', style: Theme.of(context).textTheme.titleMedium),
                FutureBuilder<List<AttrDto>>(
                  future: controller.getAttributes(),
                  builder: (context, s) {
                    final attrs = s.data;
                    if (attrs == null) return const LinearProgressIndicator();
                    if (!_routineLoaded && attrs.isNotEmpty) {
                      _routine = {attrs.first.attr_id};
                      _routineLoaded = true;
                    }
                    return Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final a in attrs)
                          FilterChip(
                            label: Text(a.name),
                            selected: _routine.contains(a.attr_id),
                            onSelected: state.busy
                                ? null
                                : (sel) => setState(
                                    () => sel
                                        ? _routine.add(a.attr_id)
                                        : _routine.remove(a.attr_id),
                                  ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 8),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Light')),
                    ButtonSegment(value: 1, label: Text('Normal')),
                    ButtonSegment(value: 2, label: Text('Heavy')),
                  ],
                  selected: {_intensity},
                  onSelectionChanged: state.busy
                      ? null
                      : (v) => setState(() => _intensity = v.first),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: state.busy || _routine.isEmpty
                      ? null
                      : () => controller.setRoutine(
                          _routine.toList()..sort(),
                          _intensity,
                        ),
                  child: const CareerLabel('train', Text('Set routine')),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 32),
        if (snap.season_complete) ...[
          const Text('The season is complete.'),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SeasonEndScreen())),
            child: const CareerLabel('season-end', Text('Begin season end')),
          ),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: state.busy || state.beatSessionActive
                      ? null
                      : controller.advanceWeek,
                  child: const Text('Advance week'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: state.busy || state.beatSessionActive
                      ? null
                      : () => controller.advanceWeeks(5),
                  child: const Text('Fast-forward'),
                ),
              ),
            ],
          ),
        ],
        // last_events is transient: rendered here, straight from the snapshot.
        if (snap.last_events.isNotEmpty) ...[
          const Divider(height: 32),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final e in snap.last_events)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('· $e'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
