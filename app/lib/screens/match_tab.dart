import 'live_pitch.dart';
import '../career_theme.dart';
import 'attack_demo.dart' show AttackDemo;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'career_label.dart';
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

class _MatchTabState extends ConsumerState<MatchTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  Map<String, int> _skills = {};
  String? _latest;
  String? _formChange;
  int? _season;

  ActiveBeatDto? _beat;
  final List<String> _log = [];
  MatchResultDto? _result;

  Future<void> _autoPlay() async {
    final result = await ref
        .read(gameControllerProvider.notifier)
        .playRoundAuto();
    if (result != null && mounted) {
      setState(() {
        _result = result;
        _formChange = null;
        _beat = null;
        _latest = null;
        _log
          ..clear()
          ..addAll(result.moments);
      });
    }
  }

  Future<void> _startInteractive() async {
    final attrs = await ref
        .read(gameControllerProvider.notifier)
        .getAttributes();
    if (!mounted) return;
    final beat = await ref
        .read(gameControllerProvider.notifier)
        .startInteractiveMatch();
    if (!mounted) return;
    if (beat == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No fixture available.')));
      return;
    }
    setState(() {
      _beat = beat;
      _skills = {for (final a in attrs) a.name: a.current};
      _latest = null;
      _result = null;
      _log.clear();
    });
  }

  Future<void> _choose(int idx) async {
    final before = ref.read(gameControllerProvider).snapshot?.form;
    final outcome = await ref
        .read(gameControllerProvider.notifier)
        .makeBeatChoice(idx);
    if (outcome == null || !mounted) return;
    setState(() {
      if (_latest != null) _log.insert(0, _latest!);
      final d = outcome.output_delta;
      _latest =
          "${_beat!.minute}′ · ${_beat!.choices[idx].text}\n"
          "${outcome.outcome_text}\n"
          "${outcome.success ? 'Success' : 'Failed'} · Output ${d > 0 ? '+' : ''}$d"
          "${outcome.goal_for ? ' · Goal' : ''}${outcome.goal_against ? ' · Conceded' : ''}"
          "${outcome.red_card
              ? ' · Red card'
              : outcome.yellow_card
              ? ' · Yellow card'
              : ''}"
          "\nScore ${outcome.goals_for} – ${outcome.goals_against}";
      if (outcome.is_complete) {
        _beat = null;
        _result = outcome.final_result;
        final after = outcome.game_state?.form;
        _formChange = before == null || after == null
            ? null
            : "Form $before → $after";
      } else {
        _beat = outcome.next_beat;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state = ref.watch(gameControllerProvider);
    final snap = state.snapshot;
    if (snap == null) return const SizedBox.shrink();

    if (_season != snap.season_number) {
      _season = snap.season_number;
      _result = null;
      _latest = null;
      _log.clear();
    }
    final closed = snap.season_complete || snap.is_break_week;
    Widget? notice;
    if (snap.season_complete) {
      notice = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('The season is complete.'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SeasonEndScreen()),
              ),
              child: const CareerLabel('season-end', Text('Begin season end')),
            ),
          ],
        ),
      );
    } else if (snap.is_break_week) {
      notice = const Center(
        child: CareerLabel(
          'rest',
          Text('International break — no fixture this week.'),
        ),
      );
    }

    final nextFixture = snap.week_fixtures.where((f) => !f.played).firstOrNull;

    return ListView(
      key: ValueKey(_beat?.beat_number),
      padding: const EdgeInsets.all(16),
      children: [
        ?notice,
        if (!closed && nextFixture != null && _beat == null)
          CareerBanner(
            caption: 'MATCH DAY',
            child: _beat == null && !state.beatSessionActive
                ? Column(
                    children: [
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          _team(
                            context,
                            'HOME',
                            nextFixture.is_home
                                ? snap.club_name
                                : nextFixture.opponent,
                            nextFixture.is_home,
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              'VS',
                              style: TextStyle(
                                fontFamily: 'Lilita',
                                fontFamilyFallback: ['Nunito'],
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                          _team(
                            context,
                            'AWAY',
                            nextFixture.is_home
                                ? nextFixture.opponent
                                : snap.club_name,
                            !nextFixture.is_home,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      CareerLabel('friendly', Text(nextFixture.date)),
                    ],
                  )
                : CareerLabel(
                    'friendly',
                    Text(
                      '${nextFixture.is_home ? 'vs' : 'at'} ${nextFixture.opponent} · ${nextFixture.date}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
          ),
        const SizedBox(height: 16),
        if (!closed && _beat == null && !state.beatSessionActive)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                onPressed: state.busy ? null : _startInteractive,
                child: const CareerLabel('play', Text('Play interactive')),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: state.busy ? null : _autoPlay,
                icon: const Icon(Icons.fast_forward),
                label: const Text('Auto-play'),
              ),
            ],
          ),
        if (!closed && _beat == null && !state.beatSessionActive)
          TextButton.icon(
            icon: const Icon(Icons.sports_soccer),
            label: const Text("Demo • Chuyền hay sút?"),
            onPressed: state.busy
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const AttackDemo()),
                  ),
          ),
        if (_latest != null)
          Semantics(
            liveRegion: true,
            child: Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_latest!),
              ),
            ),
          ),
        if (_beat != null) ...[
          Text(
            'Beat ${_beat!.beat_number}/${_beat!.total_beats} · ${_beat!.minute}\'',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 4),
          Text(
            '${_beat!.goals_for} – ${_beat!.goals_against} vs ${_beat!.opp_name} · '
            'Stamina ${_beat!.stamina} · Output ${_beat!.player_output}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (_beat!.pitchZone != null)
            LivePitch(zone: _beat!.pitchZone!, situation: _beat!.situation),
          Text(_beat!.setup, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          for (var i = 0; i < _beat!.choices.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: FilledButton.tonal(
                onPressed: state.busy ? null : () => _choose(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      Text(_beat!.choices[i].text, textAlign: TextAlign.center),
                      Text(
                        "${_beat!.choices[i].primary_attr} ${_skills[_beat!.choices[i].primary_attr] ?? '—'} · Difficulty ${_beat!.choices[i].difficulty}",
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
        if (_result != null) ...[
          const Divider(height: 32),
          Text(
            'FT ${_result!.goals_for} – ${_result!.goals_against}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (_formChange != null) Text(_formChange!),
          // Output rating shown separate from the scoreline (guide §3.4).
          Text(
            'Your rating: ${_result!.player_output} ${_result!.rating_label}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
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

Widget _team(BuildContext context, String side, String name, bool own) =>
    Expanded(
      child: Column(
        children: [
          Icon(
            Icons.shield_outlined,
            color: own ? coral : Colors.white,
            size: 34,
          ),
          Text(
            side,
            style: TextStyle(
              color: own ? coral : Colors.white,
              fontSize: 13,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            name,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
    );
