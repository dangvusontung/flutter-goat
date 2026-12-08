import 'package:flutter/material.dart';

class PitchReport extends StatelessWidget {
  const PitchReport(this.report, {super.key});

  final Map report;

  @override
  Widget build(BuildContext context) {
    final teams = report['teams'] as List;
    const labels = {
      'goals': 'Final score',
      'shots': 'Shots',
      'onTarget': 'Shots on target',
      'controlledTicks': 'Possession',
      'attempts': 'Passes completed / attempted',
      'corners': 'Corners awarded',
      'fouls': 'Fouls committed',
      'offsides': 'Offsides',
      'yellow': 'Yellow cards',
      'red': 'Red cards',
    };
    String value(int team, String key) {
      if (key == 'attempts')
        return "${teams[team]['completions']} / ${teams[team][key]}";
      if (key == 'controlledTicks') {
        final sum = teams[0][key] + teams[1][key];
        return sum == 0 ? '—' : '${(100 * teams[team][key] / sum).round()}%';
      }
      return '${teams[team][key]}';
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Match report'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Statistics'),
              Tab(text: 'All Actions'),
              Tab(text: 'Highlights'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            ListView(
              children: [
                const ListTile(leading: Text('Blue'), trailing: Text('Red')),
                for (final item in labels.entries)
                  ListTile(
                    leading: Text(value(0, item.key)),
                    title: Text(item.value, textAlign: TextAlign.center),
                    trailing: Text(value(1, item.key)),
                  ),
              ],
            ),
            _Timeline(report, highlights: false),
            _Timeline(report, highlights: true),
          ],
        ),
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline(this.report, {required this.highlights});

  final Map report;
  final bool highlights;

  @override
  Widget build(BuildContext context) {
    final names = report['names'] as List;
    final groups = <String, List<Map>>{};
    final details = report['details'] as Map?;
    final deliveries = {
      for (final pair in (details?['deliveries'] ?? const [])) pair[0]: pair[1],
    };
    final teamsByPlayer = {for (var i = 0; i < 22; i++) i: i ~/ 11};
    final assists = <int, int>{};
    Map? lastPass;

    for (final record in (report['actions'] as List).cast<Map>()) {
      final kind = record['incident'];
      if (kind is Map && kind.containsKey('possession')) continue;
      if (kind is Map && kind.containsKey('substitution')) {
        teamsByPlayer[kind['substitution']['incoming'] as int] =
            record['team'] as int;
      }
      if (kind == 'passCompleted') {
        lastPass = record;
      } else if (kind == 'shotTaken') {
        if (lastPass != null &&
            lastPass['team'] == record['team'] &&
            lastPass['controller'] == record['actor'] &&
            lastPass['actor'] != record['actor']) {
          assists[record['action'] as int] = lastPass['actor'] as int;
        }
        lastPass = null;
      } else if (const {
        'passPlayed',
        'actionEnded',
        'heavyTouch',
        'tackleWon',
        'interception',
        'foulConfirmed',
        'offsideOffence',
        'cornerAwarded',
        'kickOff',
        'halfTime',
      }.contains(kind)) {
        lastPass = null;
      }
      // Period markers and penalty awards have their own displayed clock.
      final separate =
          record['action'] == 0 ||
          kind == 'penaltyAwarded' ||
          kind == 'restartRetaken';
      final key = separate
          ? "event-${record['order']}"
          : "action-${record['action']}";
      groups.putIfAbsent(key, () => []).add(record);
    }
    final rows = <({int order, int tick, String title, String subtitle})>[];
    final score = [0, 0];
    for (final records in groups.values) {
      final first = records.first;
      final last = records.last;
      final kinds = records.map((r) => r['incident']).toSet();
      final actor = first['actor'];
      final controller = last['controller'];
      final player = actor == null ? '' : names[actor] as String;
      String title;
      String subtitle = player;
      var highlight = true;
      Map time = last;
      if (kinds.contains('goalOverturned')) {
        title = 'Goal disallowed · offside';
      } else if (kinds.contains('goalAwarded')) {
        final goal = records.firstWhere((r) => r['incident'] == 'goalAwarded');
        score[goal['team'] as int]++;
        final scorer = goal['actor'] as int?;
        final ownGoal = scorer != null && teamsByPlayer[scorer] != goal['team'];
        final label = ownGoal
            ? 'Own goal'
            : kinds.contains('penaltyKick')
            ? 'Penalty goal'
            : 'Goal';
        title = label + ' · ' + score.join('–');
        subtitle = scorer == null ? '' : names[scorer];
        final assist = assists[goal['action']];
        if (!ownGoal && assist != null)
          subtitle += ' · Assist: ' + names[assist];
        time = goal;
      } else if (kinds.contains('dismissal')) {
        title = kinds.contains('caution')
            ? 'Second yellow · dismissal'
            : 'Red card';
      } else if (kinds.contains('caution')) {
        title = 'Yellow card';
      } else if (kinds.contains('shotTaken')) {
        if (kinds.contains('keeperClaim')) {
          title = 'Shot saved · held';
        } else if (kinds.contains('keeperParry')) {
          title = 'Shot saved · parried';
        } else if (kinds.contains('block')) {
          title = kinds.contains('shotOnTarget')
              ? 'Goal-line clearance'
              : 'Shot blocked';
        } else if (kinds.contains('woodwork')) {
          title = 'Shot hit the woodwork';
        } else {
          title = kinds.contains('shotOnTarget')
              ? 'Shot on target'
              : 'Shot off target';
        }
        if (kinds.contains('shotCancelled')) title = 'Kick ruled out';
        if (kinds.contains('penaltyKick')) title = 'Penalty kick · $title';
      } else if (kinds.contains('penaltyAwarded')) {
        title = 'Penalty awarded';
      } else if (first['incident'] is Map &&
          first['incident'].containsKey('substitution')) {
        final sub = first['incident']['substitution'];
        title = 'Substitution';
        subtitle = names[sub['outgoing']] + ' → ' + names[sub['incoming']];
      } else if (kinds.contains('kickOff')) {
        title = first['tick'] == report['firstHalfTicks']
            ? 'Second-half kick-off'
            : 'Kick-off';
      } else if (kinds.contains('halfTime')) {
        title = 'Half-time';
      } else if (kinds.contains('fullTime')) {
        title = 'Full-time';
      } else {
        highlight = false;
        if (kinds.contains('passPlayed')) {
          final delivery = first['execution'];
          if (delivery is Map && delivery['receiver'] != null)
            subtitle = player + ' → ' + names[delivery['receiver']];
          final label =
              const {
                'cross': 'Cross',
                'lofted': 'Lofted pass',
                'curved': 'Curved pass',
                'through': 'Through ball',
              }[deliveries[first['action']]] ??
              'Pass';
          title = kinds.contains('passCompleted')
              ? '$label completed'
              : kinds.contains('interception')
              ? '$label intercepted'
              : '$label incomplete';
        } else if (kinds.contains('carryStarted')) {
          final distance = last['incident'];
          if (distance is! Map || !distance.containsKey('carryEnded')) continue;
          title =
              "Carry · ${(distance['carryEnded']['centimetres'] / 100).toStringAsFixed(1)} m";
        } else {
          const labels = {
            'takeOnWon': 'Successful take-on',
            'takeOnLost': 'Failed take-on',
            'feintFailed': 'Failed step-over',
            'feintSucceeded': 'Successful step-over',
            'cornerAwarded': 'Corner awarded',
            'foulConfirmed': 'Foul',
            'offsideOffence': 'Offside',
            'tackleWon': 'Tackle won',
            'heavyTouch': 'Heavy touch',
            'restartRetaken': 'Restart retaken',
            'advantagePlayed': 'Advantage played',
            'advantageRecalled': 'Advantage recalled',
            'advantageRealised': 'Advantage realised',
            'interception': 'Interception',
          };
          title =
              kinds.map((k) => labels[k]).whereType<String>().firstOrNull ?? '';
          if (title.isEmpty) continue;
        }
        if (kinds.contains('tackleWon') && kinds.contains('takeOnLost')) {
          final tackle = records.firstWhere(
            (r) => r['incident'] == 'tackleWon',
          );
          if (tackle['actor'] != null)
            subtitle += ' · Tackle: ' + names[tackle['actor']];
        }
        if (kinds.contains('interception') && kinds.contains('passPlayed')) {
          final interception = records.firstWhere(
            (r) => r['incident'] == 'interception',
          );
          if (interception['actor'] != null)
            subtitle += ' · Intercepted by ' + names[interception['actor']];
        }
        if (controller != null)
          subtitle = '$subtitle · Control: ${names[controller]}';
      }
      if (highlights && !highlight) continue;
      rows.add((
        order: time['order'] as int,
        tick: time['tick'] as int,
        title: title,
        subtitle: subtitle,
      ));
    }
    if (!highlights) {
      const labels = {
        'GoalKick': 'Goal kick',
        'Throw': 'Throw-in',
        'Free': 'Direct free kick',
        'Indirect': 'Indirect free kick',
        'DropBall': 'Dropped ball',
      };
      for (final award in (details?['restarts'] ?? const [])) {
        final label = labels[award['kind']];
        if (label == null) continue;
        rows.add((
          order: award['id'] as int,
          tick: award['tick'] as int,
          title: label,
          subtitle: names[award['taker']] as String,
        ));
      }
    }
    rows.sort((a, b) => a.order.compareTo(b.order));
    return ListView.builder(
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final row = rows[i];
        final half = report['firstHalfTicks'] as int;
        final firstHalf = row.tick < half || row.title == 'Half-time';
        final start = firstHalf ? 0 : half;
        var liveTicks = row.tick - start;
        for (final span in (report['deadSpans'] ?? const [])) {
          final first = (span[0] as int).clamp(start + 1, row.tick + 1);
          final last = (span[1] as int).clamp(start, row.tick);
          if (last >= first) liveTicks -= last - first + 1;
        }
        final minute = liveTicks * ((report["clockScale"] as int?) ?? 1) ~/ 300;
        final base = firstHalf ? 0 : 45;
        final clock = minute > 45
            ? '${base + 45}+${minute - 45}′'
            : '${base + minute}′';
        return ListTile(
          leading: Text(clock),
          title: Text(row.title),
          subtitle: row.subtitle.isEmpty ? null : Text(row.subtitle),
        );
      },
    );
  }
}
