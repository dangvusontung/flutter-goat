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
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: LayoutBuilder(
                builder: (context, bounds) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: bounds.maxWidth),
                    child: DataTable(
                      dataTextStyle: Theme.of(context).textTheme.bodySmall,
                      horizontalMargin: 12,
                      columnSpacing: 16,
                      columns: const [
                        DataColumn(numeric: true, label: Text('#')),
                        DataColumn(label: Text('Club')),
                        DataColumn(numeric: true, label: Text('Pts')),
                        DataColumn(numeric: true, label: Text('P')),
                        DataColumn(numeric: true, label: Text('W')),
                        DataColumn(numeric: true, label: Text('D')),
                        DataColumn(numeric: true, label: Text('L')),
                        DataColumn(numeric: true, label: Text('GD')),
                      ],
                      rows: [
                        for (final r in rows)
                          DataRow(
                            color: r.is_player_club
                                ? WidgetStateProperty.all(
                                    CareerPalette.selected,
                                  )
                                : null,
                            cells: [
                              DataCell(Text('${r.position}')),
                              DataCell(
                                Text(
                                  r.club_name,
                                  style: r.is_player_club
                                      ? Theme.of(context).textTheme.titleMedium
                                      : null,
                                ),
                              ),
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
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
