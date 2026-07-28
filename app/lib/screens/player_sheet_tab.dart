import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bridge/dtos.dart';
import '../state/game_controller.dart';

/// Player Sheet (guide §3.2): read-only identity screen.
class PlayerSheetTab extends ConsumerWidget {
  const PlayerSheetTab({super.key});

  static const _lifestyleLabels = ['Professional', 'Balanced', 'Flashy'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(gameControllerProvider.select((s) => s.snapshot));
    if (snap == null) return const SizedBox.shrink();
    final controller = ref.read(gameControllerProvider.notifier);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('${snap.player_name} · ${kPositions[snap.position]}',
            style: Theme.of(context).textTheme.headlineSmall),
        Text('${snap.club_name} · ${snap.div_name} · ${snap.nationality}'),
        Text('Age ${snap.age_years} · OVR ${snap.ovr} · '
            'Wage ${_wageLabel(snap.wage_annual)}/yr'),
        const SizedBox(height: 8),
        Wrap(spacing: 16, children: [
          Text('Energy ${snap.energy}'),
          Text('Form ${snap.form}'),
          Text(snap.injury_weeks > 0
              ? 'Injured: ${snap.injury_weeks}w'
              : 'Fit'),
          // Lifestyle is a read-only status — it emerges from the career.
          Text('Lifestyle: ${_lifestyleLabels[snap.lifestyle.clamp(0, 2)]}'),
        ]),
        const Divider(height: 32),
        Text('Families', style: Theme.of(context).textTheme.titleMedium),
        FutureBuilder<FamilyDto?>(
          future: controller.getFamilies(),
          builder: (context, s) {
            final families = s.data;
            if (families == null) return const LinearProgressIndicator();
            return Column(children: [
              for (final e in families.asMap().entries)
                _FamilyBar(e.key, e.value),
            ]);
          },
        ),
        const Divider(height: 32),
        Text('Attributes', style: Theme.of(context).textTheme.titleMedium),
        FutureBuilder<List<AttrDto>>(
          future: controller.getAttributes(),
          builder: (context, s) {
            final attrs = s.data;
            if (attrs == null) return const LinearProgressIndicator();
            return Column(children: [for (final a in attrs) _AttrBar(a)]);
          },
        ),
        const Divider(height: 32),
        Text('Roles', style: Theme.of(context).textTheme.titleMedium),
        FutureBuilder<List<RoleDto>>(
          future: controller.getRoles(),
          builder: (context, s) {
            final roles = s.data;
            if (roles == null) return const LinearProgressIndicator();
            return Column(
              children: [
                for (final r in roles)
                  ListTile(
                    dense: true,
                    title: Text(r.name),
                    subtitle: Text(r.familiarity),
                    trailing: Text('${r.rating}'),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  static String _wageLabel(int annual) {
    // Display formatting only — never feeds back into the core.
    if (annual >= 1000000) return '£${(annual / 1000000).toStringAsFixed(1)}M';
    if (annual >= 1000) return '£${(annual / 1000).round()}k';
    return '£$annual';
  }
}

class _FamilyBar extends StatelessWidget {
  final String name;
  final int value;
  const _FamilyBar(this.name, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 90, child: Text(name)),
          Expanded(
            child: LinearProgressIndicator(value: value / 100, minHeight: 10),
          ),
          SizedBox(
            width: 40,
            child: Text(' $value', style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _AttrBar extends StatelessWidget {
  final AttrDto attr;
  const _AttrBar(this.attr);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(attr.name)),
          Expanded(
            child: Stack(
              children: [
                LinearProgressIndicator(
                  value: attr.potential / 100,
                  minHeight: 10,
                  color: Colors.white24,
                  backgroundColor: Colors.white10,
                ),
                LinearProgressIndicator(
                  value: attr.current / 100,
                  minHeight: 10,
                  backgroundColor: Colors.transparent,
                ),
              ],
            ),
          ),
          SizedBox(
            width: 70,
            child: Text(' ${attr.current}/${attr.potential}',
                style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
