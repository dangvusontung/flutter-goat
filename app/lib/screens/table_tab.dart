import '../career_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/game_controller.dart';

/// League Table (guide §3.5). Refetches whenever the snapshot changes.
class TableTab extends ConsumerWidget {
  const TableTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(gameControllerProvider.select((s) => s.snapshot));
    final controller = ref.read(gameControllerProvider.notifier);
    return FutureBuilder(
      key: ValueKey(snap?.season_round),
      future: controller.getTable(),
      builder: (context, s) {
        final rows = s.data;
        if (rows == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            CareerBanner(
              caption: 'LEAGUE',
              child: Text(
                'Standings',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                horizontalMargin: 10,
                columnSpacing: 16,
                columns: const [
                  DataColumn(label: Text('#')),
                  DataColumn(label: Text('Club')),
                  DataColumn(label: Text('Pts')),
                  DataColumn(label: Text('P')),
                  DataColumn(label: Text('W')),
                  DataColumn(label: Text('D')),
                  DataColumn(label: Text('L')),
                  DataColumn(label: Text('GD')),
                ],
                rows: [
                  for (final r in rows)
                    DataRow(
                      color: r.is_player_club
                          ? WidgetStateProperty.all(
                              coral.withValues(alpha: 0.15),
                            )
                          : null,
                      cells: [
                        DataCell(Text('${r.position}')),
                        DataCell(Text(r.club_name)),
                        DataCell(Text('${r.points}')),
                        DataCell(Text('${r.played}')),
                        DataCell(Text('${r.won}')),
                        DataCell(Text('${r.drawn}')),
                        DataCell(Text('${r.lost}')),
                        DataCell(Text('${r.goal_difference}')),
                      ],
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
