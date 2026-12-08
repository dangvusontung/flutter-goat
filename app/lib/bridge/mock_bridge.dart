import 'dart:convert';
import 'package:flutter/services.dart';

import 'bridge_api.dart';
import 'dtos.dart';
import 'persistence.dart';

/// Deterministic, self-contained mock of the Rust core, used on web and in
/// tests where the native library can't load. Seeded LCG, in-memory career
/// sim. All narrative strings live here (text is data — the UI invents no
/// prose). DTO shapes mirror CLIENT-IMPL §5 exactly, like FrbBridge.
class MockBridge implements BridgeApi {
  /// The world exists before any career does: list_clubs must work on the
  /// create-player screen, ahead of new_game (guide §3.1). new_game then
  /// re-rolls the world from the chosen seed.
  MockBridge() {
    _generateWorld();
  }

  _Lcg _rng = _Lcg(1);
  int _seed = 1;

  List<_Club> _clubs = const [];
  List<List<(int, int)>> _rounds = const []; // round-robin pairings per round

  // Player
  String _nationality = '';
  @override
  Future<List<String>> listNationalities() async => const LineSplitter().convert(await rootBundle.loadString('assets/nationalities.txt'));

  String _playerName = '';
  int _position = 0;
  int _clubId = 0;
  int _age = 17;
  List<AttrDto> _attrs = const [];
  List<RoleDto> _roles = const [];
  List<int> _routineAttrIds = const [0, 1];
  int _intensity = 1; // 0=Low 1=Medium 2=High
  int _energy = 90;
  int _form = 50;
  int _injuryWeeks = 0;
  int _intensityTotal = 0;
  int _weeksTrained = 0;
  int _wageAnnual = 0;
  int _savings = 0;
  int _contractSeasonsLeft = 3;

  // Calendar
  int _seasonNumber = 1;
  int _weekIndex = 0; // 0..7 over 8 calendar weeks; week 3 is the break
  bool _trainingDone = false;
  bool _isRetired = false;

  // Stats
  int _seasonGoals = 0;
  int _seasonAssists = 0;
  int _outputSum = 0;
  int _apps = 0;
  int _careerGoals = 0;
  int _careerAssists = 0;
  int _seasonsAtClub = 0;
  int _careerTrophies = 0;

  Map<int, _Row> _table = {};
  List<String> _lastEvents = [];
  List<_Beat> _beats = _fallbackBeats;
  _Session? _session;
  List<TransferOfferDto>? _offersCache;
  bool _agitated = false;

  static const _breakWeek = 3; // week index of the international break
  static const _retireAge = 36;

  // ---------------------------------------------------------------- utils

  void _checkSession(String fn) {
    if (_session != null) {
      throw StateError(
          '$fn blocked: an interactive match session is active (session lock)');
    }
  }

  int get _roundIndex =>
      const [0, 1, 2, -1, 3, 4, 5, 6][_weekIndex]; // -1 = break week

  bool get _seasonComplete => _seasonRounds >= _rounds.length;
  int get _seasonRounds =>
      _weekIndex > _breakWeek ? _weekIndex - 1 : _weekIndex;

  int get _lifestyle {
    if (_weeksTrained == 0) return 1;
    final avg = _intensityTotal / _weeksTrained;
    return avg >= 1.5 ? 0 : (avg >= 0.75 ? 1 : 2);
  }

  int get _ovr =>
      _attrs.isEmpty ? 50 : _attrs.map((a) => a.current).reduce((a, b) => a + b) ~/ _attrs.length;

  GoatGameState _snapshot([List<String>? events]) => GoatGameState(
        player_name: _playerName,
        age_years: _age,
        age_weeks_in_year: 0,
        energy: _energy.clamp(0, 100),
        ovr: _ovr,
        injury_weeks: _injuryWeeks,
        position: _position,
        club_name: _clubs[_clubId].name,
        div_name: 'Premier Division',
        nationality: _nationality,
        season_number: _seasonNumber,
        season_round: _seasonRounds,
        rounds_per_season: _rounds.length,
        form: _form.clamp(0, 100),
        season_goals: _seasonGoals,
        season_matches: _apps,
        is_suspended: false,
        contract_seasons_left: _contractSeasonsLeft,
        wage_annual: _wageAnnual,
        savings: _savings,
        power_ladder: _agitated ? 1 : 0,
        yellow_cards_season: 0,
        discipline_rep: 0,
        career_goals: _careerGoals,
        career_matches: _apps + (_seasonNumber - 1) * _rounds.length,
        career_seasons: _seasonNumber - 1,
        league_titles: _careerTrophies,
        player_of_year_wins: 0,
        sporting_rep: (40 + _careerTrophies * 10).clamp(0, 100),
        club_fan_rep: (50 + _seasonsAtClub * 5).clamp(0, 100),
        character_rep: _agitated ? 35 : 55,
        lifestyle: _lifestyle,
        is_retired: _isRetired,
        has_rival: false,
        rival_name: '',
        routine_intensity: _intensity,
        routine_focus_attr_names: [
          for (final id in _routineAttrIds)
            if (id >= 0 && id < _attrs.length) _attrs[id].name,
        ],
        last_events: List.unmodifiable(events ?? _lastEvents),
        calendar_week: _weekIndex,
        calendar_weeks: 8,
        calendar_week_label: 'Season $_seasonNumber · Week ${_weekIndex + 1}',
        is_break_week: _weekIndex == _breakWeek && !_seasonComplete,
        week_fixtures: _fixtures(),
        week_fixtures_played: 0,
        week_training_done: _trainingDone,
      );

  List<WeekFixtureDto> _fixtures() {
    if (_seasonComplete || _roundIndex < 0) return const [];
    final (h, a) = _rounds[_roundIndex].firstWhere(
      (m) => m.$1 == _clubId || m.$2 == _clubId,
    );
    return [
      WeekFixtureDto(
        round: _roundIndex,
        opponent: _clubs[h == _clubId ? a : h].name,
        opp_strength: _clubs[h == _clubId ? a : h].prestige,
        is_home: h == _clubId,
        played: false,
        date: 'Round ${_roundIndex + 1} · Week ${_weekIndex + 1}',
      ),
    ];
  }

  // --------------------------------------------------------------- world

  void _generateWorld() {
    const names = [
      ('Northgate', 'England'),
      ('Real Meridian', 'Spain'),
      ('Athletic Quay', 'England'),
      ('Union Harbor', 'Germany'),
      ('Castleford', 'England'),
      ('Sporting Delta', 'Portugal'),
      ('Rovers 1892', 'England'),
      ('Kingsfield', 'Scotland'),
    ];
    _clubs = [
      for (var i = 0; i < names.length; i++)
        _Club(i, names[i].$1, names[i].$2, _rng.range(40, 90)),
    ];
    // Circle-method round robin: 8 teams, 7 rounds (keep first team fixed,
    // rotate the rest each round).
    final rotated = <List<(int, int)>>[];
    var ring = List.generate(8, (i) => i);
    for (var r = 0; r < 7; r++) {
      rotated.add([
        for (var i = 0; i < 4; i++) (ring[i], ring[ring.length - 1 - i]),
      ]);
      ring = [ring[0], ring[ring.length - 1], ...ring.sublist(1, ring.length - 1)];
    }
    _rounds = rotated;
    _table = {for (final c in _clubs) c.id: _Row()};
  }

  // ------------------------------------------------------------ bridge API

  @override
  Future<bool> hasActiveGame() async => _playerName.isNotEmpty;

  @override
  Future<GoatGameState?> getState() async =>
      _playerName.isEmpty ? null : _snapshot();

  @override
  Future<bool> loadBeatLibrary(String json) async {
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) return false;
      final situations = decoded['situations'];
      final choices = decoded['choices'];
      if (situations is! List || situations.isEmpty || choices is! List) {
        return false;
      }
      final parsedChoices = <_Choice>[];
      for (final c in choices) {
        if (c is! Map<String, dynamic> || c['text'] is! String) return false;
        parsedChoices.add(_Choice(
          c['text'] as String,
          [for (final t in (c['tags'] as List? ?? const [])) '$t'],
        ));
      }
      String toneOf(_Choice c) {
        if (c.tags.contains('aggressive')) return 'bold';
        if (c.tags.contains('safe')) return 'calm';
        return 'selfless';
      }

      final parsed = <_Beat>[];
      for (final s in situations) {
        if (s is! Map<String, dynamic> || s['setup'] is! String) return false;
        final tags = {for (final t in (s['tags'] as List? ?? const [])) '$t'};
        final matched = [
          for (final c in parsedChoices)
            if (c.tags.any(tags.contains)) (c.text, toneOf(c)),
        ].take(3).toList();
        if (matched.isEmpty) continue;
        parsed.add(_Beat(s['id'] as String? ?? 'beat', s['setup'] as String,
            matched));
      }
      if (parsed.isEmpty) return false;
      _beats = parsed;
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<ClubDto>> listClubs(int seed) async => [
        for (final c in _clubs)
          ClubDto(
            club_id: c.id,
            name: c.name,
            strength: c.prestige,
            div_name: 'Premier Division',
            div_idx: 0,
          ),
      ];

  static const roleNames = [
    'Centre Back', 'Sweeper', 'Full Back', 'Wing Back', 'Defensive Mid',
    'Central Mid', 'Box-to-Box', 'Attacking Mid', 'Winger', 'Inside Forward',
    'Target Forward', 'Pressing Forward', 'Complete Forward', 'Trequartista',
  ];

  @override
  Future<List<CreationRole>> listRolesForCreation() async => [
    for (var i = 0; i < roleNames.length; i++) (id: i, name: roleNames[i]),
  ];

  @override
  Future<GoatGameState> newGame(String playerName, int position, int clubId,
      int seed, int lifestyle, {int? primaryRole, String? nationality}) async {
    _seed = seed;
    _rng = _Lcg(seed);
    _generateWorld();
    _playerName = playerName;
    _position = position.clamp(0, 7);
    _clubId = clubId;
    _nationality = nationality ?? _clubs[_clubId].nation;
    _age = 17;
    _seasonNumber = 1;
    _weekIndex = 0;
    _trainingDone = false;
    _isRetired = false;
    _energy = 90;
    _form = 50;
    _injuryWeeks = 0;
    _intensityTotal = 0;
    _weeksTrained = 0;
    _seasonGoals = _seasonAssists = _outputSum = _apps = 0;
    _careerGoals = _careerAssists = _seasonsAtClub = _careerTrophies = 0;
    _session = null;
    _offersCache = null;
    _agitated = false;
    _routineAttrIds = const [0, 1];
    _intensity = 1;
    _wageAnnual = _clubs[_clubId].prestige * 100000;
    _savings = 0;
    _contractSeasonsLeft = 3;

    const attrDefs = [
      ('Finishing', 'shooting'),
      ('Short Passing', 'passing'),
      ('Dribbling', 'dribbling'),
      ('Sprint Speed', 'pace'),
      ('Stamina', 'physical'),
      ('Tackling', 'defending'),
    ];
    // Positions favour different attributes.
    const keyAttr = [0, 0, 2, 1, 1, 5, 3, 5]; // per position index 0-7
    _attrs = [
      for (var i = 0; i < attrDefs.length; i++)
        () {
          final current = _rng.range(42, 58) + (keyAttr[_position] == i ? 8 : 0);
          return AttrDto(
            attr_id: i,
            name: attrDefs[i].$1,
            family: attrDefs[i].$2,
            current: current,
            potential: current + _rng.range(15, 35),
          );
        }(),
    ];
    const keyRole = [12, 8, 8, 7, 5, 4, 2, 0];
    _roles = [
      for (var i = 0; i < roleNames.length; i++)
        () {
          final rating =
              _rng.range(20, 45) + ((primaryRole ?? keyRole[_position]) == i ? 30 : 0);
          return RoleDto(
            name: roleNames[i],
            rating: rating,
            familiarity: rating >= 60
                ? 'Natural'
                : rating >= 40
                    ? 'Competent'
                    : rating >= 20
                        ? 'Awkward'
                        : 'Unfamiliar',
          );
        }(),
    ];
    _lastEvents = ['$_playerName signs for ${_clubs[_clubId].name}.'];
    return _snapshot();
  }

  @override
  Future<List<AttrDto>> getAttributes() async => List.unmodifiable(_attrs);

  @override
  Future<FamilyDto> getFamilies() async {
    int avg(String family) {
      final members = _attrs.where((a) => a.family == family);
      if (members.isEmpty) return 0;
      return members.map((a) => a.current).reduce((a, b) => a + b) ~/
          members.length;
    }

    return FamilyDto(
      pace: avg('pace'),
      shooting: avg('shooting'),
      passing: avg('passing'),
      dribbling: avg('dribbling'),
      defending: avg('defending'),
      physical: avg('physical'),
    );
  }

  @override
  Future<List<RoleDto>> getRoles() async => List.unmodifiable(_roles);

  @override
  Future<List<PeerDto>> getPeers() async {
    const names = [
      ('M. Okafor', 'Nigeria'),
      ('L. Brandt', 'Germany'),
      ('R. Vasiljev', 'Serbia'),
      ('T. Nakamura', 'Japan'),
      ('D. Ferreira', 'Portugal'),
      ('J. Osei', 'Ghana'),
      ('A. Kowalczyk', 'Poland'),
      ('E. Moreau', 'France'),
    ];
    final rng = _Lcg(_seed ^ 0x5eed);
    return [
      for (final (name, nation) in names)
        PeerDto(
          name: name,
          nationality: nation,
          career_goals: rng.range(0, 30),
          career_matches: rng.range(10, 60),
          avg_output: rng.range(45, 70),
          titles: rng.range(0, 2),
          is_rival: false,
        ),
    ];
  }

  @override
  Future<GoatGameState> setRoutine(List<int> attrIds, int intensity) async {
    _checkSession('set_routine');
    _routineAttrIds = attrIds;
    _intensity = intensity.clamp(0, 2);
    return _snapshot();
  }

  @override
  Future<GoatGameState> advanceWeek() async => _advanceOne();

  @override
  Future<GoatGameState> advanceWeeks(int n) async {
    _checkSession('advance_weeks');
    var state = _snapshot();
    for (var i = 0; i < n; i++) {
      state = _advanceOne();
      // Manage-by-exception: stop fast-forward on the first noteworthy event
      // or when the season ends.
      if (_lastEvents.isNotEmpty || _seasonComplete) break;
    }
    return state;
  }

  /// One week step. Training week → train; match pending → auto-play quietly.
  GoatGameState _advanceOne() {
    _checkSession('advance_week');
    if (_isRetired) return _snapshot();
    _lastEvents = [];

    if (_seasonComplete) {
      _lastEvents = ['Season $_seasonNumber is complete.'];
      return _snapshot();
    }

    if (_weekIndex == _breakWeek) {
      _energy += 30;
      _weekIndex++;
      _trainingDone = false;
      _lastEvents = ['International break. The squad rests and resets.'];
      return _snapshot();
    }

    if (_trainingDone) {
      // Match still pending: auto-play it quietly, then move to next week.
      _playCurrentRound(outputBonus: 0);
      return _snapshot();
    }

    // Training week.
    final events = <String>[];
    if (_injuryWeeks > 0) {
      _injuryWeeks--;
      events.add('Rehab continues. $_injuryWeeks week(s) until full training.');
    } else {
      for (final id in _routineAttrIds) {
        if (id < 0 || id >= _attrs.length) continue;
        if (_rng.nextInt() % 100 < (_intensity + 1) * 25) {
          final a = _attrs[id];
          if (a.current < a.potential) {
            _attrs[id] = AttrDto(
              attr_id: a.attr_id,
              name: a.name,
              family: a.family,
              current: a.current + 1,
              potential: a.potential,
            );
          }
        }
      }
      _weeksTrained++;
      _intensityTotal += _intensity;
      // Flashpoints: injuries and breakthroughs.
      final roll = _rng.nextInt() % 100;
      if (roll < 5 && _intensity == 2) {
        _injuryWeeks = _rng.range(1, 3);
        events.add(
            'Training injury. Out for $_injuryWeeks week(s). Heavy routines carry risk.');
      } else if (roll < 12) {
        final id = _routineAttrIds[_rng.nextInt() % _routineAttrIds.length];
        final a = _attrs[id];
        if (a.current < a.potential) {
          _attrs[id] = AttrDto(
            attr_id: a.attr_id,
            name: a.name,
            family: a.family,
            current: a.current + 2,
            potential: a.potential,
          );
          events.add('Breakthrough in training — ${a.name} leaps forward.');
        }
      }
    }
    _energy = (_energy + 20 - 5 * _intensity).clamp(0, 100);
    _trainingDone = true;
    _lastEvents = events;
    return _snapshot();
  }

  @override
  Future<(GoatGameState, MatchResultDto)> playRound(bool interactive) async {
    // Note: `interactive` is ignored (guide §3.4) — always auto-plays.
    // Also the escape hatch for an abandoned interactive session.
    _session = null;
    if (_seasonComplete) throw StateError('No fixture: the season is complete.');
    if (_roundIndex < 0) throw StateError('No fixture: international break week.');
    final result = _playCurrentRound(outputBonus: 0);
    return (_snapshot(), result);
  }

  MatchResultDto _playCurrentRound({required int outputBonus}) {
    final events = <String>[];
    var output = 50;
    var goalsFor = 0;
    var goalsAgainst = 0;
    // Every fixture in the round.
    for (final (home, away) in _rounds[_roundIndex]) {
      final playerMatch = home == _clubId || away == _clubId;
      final hg = _goalsFor(_clubs[home], _clubs[away],
          playerBoost: home == _clubId, bonus: playerMatch ? outputBonus : 0);
      final ag = _goalsFor(_clubs[away], _clubs[home],
          playerBoost: away == _clubId, bonus: playerMatch ? outputBonus : 0);
      _applyResult(home, away, hg, ag);
      if (playerMatch) {
        goalsFor = home == _clubId ? hg : ag;
        goalsAgainst = home == _clubId ? ag : hg;
        output = (_ovr ~/ 2 + _form ~/ 3 + _rng.range(0, 30) + outputBonus * 5)
            .clamp(0, 100);
        final goals =
            ((output - 40) / 18).floor().clamp(0, 3) + (_position <= 1 ? 1 : 0);
        final assists = (output / 40).floor().clamp(0, 2);
        _seasonGoals += goals;
        _seasonAssists += assists;
        _careerGoals += goals;
        _careerAssists += assists;
        _outputSum += output;
        _apps++;
        _form = (_form * 0.6 + output * 0.4).round();
        events.add('⚽ ${_clubs[home].name} $hg - $ag ${_clubs[away].name}');
        if (goals > 0) {
          events.add(goals == 1
              ? '$_playerName scores.'
              : '$_playerName scores $goals.');
        }
        if (assists > 0) events.add('$_playerName provides $assists assist(s).');
        if (_injuryWeeks == 0 && _rng.nextInt() % 100 < 4) {
          _injuryWeeks = _rng.range(1, 4);
          events.add('$_playerName limps off. Out $_injuryWeeks week(s).');
        }
      }
    }
    _weekIndex++;
    _trainingDone = false;
    _lastEvents = _seasonComplete
        ? [...events, 'Season $_seasonNumber is complete.']
        : events;
    final stars = (output / 20).round().clamp(0, 5);
    return MatchResultDto(
      player_output: output,
      goals_for: goalsFor,
      goals_against: goalsAgainst,
      rating_label: '★' * stars + '☆' * (5 - stars),
      moments: events.take(5).toList(),
      yellow_cards: 0,
      red_card: false,
    );
  }

  int _goalsFor(_Club team, _Club opp,
      {required bool playerBoost, required int bonus}) {
    final diff = team.prestige -
        opp.prestige +
        (playerBoost ? (_ovr - 55) ~/ 4 : 0) +
        bonus * 4;
    final expected = (1.4 + diff / 25).clamp(0.2, 4.0);
    return (expected + _rng.nextDouble() * 2 - 0.8)
        .floor()
        .clamp(0, 6);
  }

  void _applyResult(int home, int away, int hg, int ag) {
    final h = _table[home]!;
    final a = _table[away]!;
    h.played++;
    a.played++;
    h.gf += hg; h.ga += ag;
    a.gf += ag; a.ga += hg;
    if (hg > ag) { h.won++; h.pts += 3; a.lost++; }
    else if (hg < ag) { a.won++; a.pts += 3; h.lost++; }
    else { h.drawn++; a.drawn++; }
  }

  @override
  Future<ActiveBeatDto?> startInteractiveMatch() async {
    _checkSession('start_interactive_match');
    if (_seasonComplete || _roundIndex < 0) return null;
    final picks = <_Beat>[];
    final pool = List.of(_beats);
    for (var i = 0; i < 3 && pool.isNotEmpty; i++) {
      picks.add(pool.removeAt(_rng.nextInt() % pool.length));
    }
    _session = _Session(picks, playerOutput: 50);
    return _activeBeat();
  }

  String get _oppName {
    final (h, a) = _rounds[_roundIndex].firstWhere(
      (m) => m.$1 == _clubId || m.$2 == _clubId,
    );
    final opp = h == _clubId ? a : h;
    return _clubs[opp].name;
  }

  ActiveBeatDto _activeBeat() {
    final s = _session!;
    final b = s.beats[s.index];
    return ActiveBeatDto(
      beat_id: s.index,
      setup: b.text,
      choices: [
        for (var i = 0; i < b.choices.length; i++)
          BeatChoiceDto(
            text: b.choices[i].$1,
            primary_attr: switch (b.choices[i].$2) {
              'bold' => 'Finishing',
              'selfless' => 'Vision',
              _ => 'Short Passing',
            },
            difficulty: switch (b.choices[i].$2) {
              'bold' => 65,
              'selfless' => 45,
              _ => 35,
            },
          ),
      ],
      minute: (s.index * 30 + 15).clamp(0, 90),
      player_output: s.playerOutput,
      goals_for: 0,
      goals_against: 0,
      stamina: (100 - s.index * 20).clamp(0, 100),
      beat_number: s.index + 1,
      total_beats: s.beats.length,
      opp_name: _oppName,
    );
  }

  @override
  Future<BeatOutcomeDto?> makeBeatChoice(int choiceIdx) async {
    final s = _session;
    if (s == null) return null;
    final beat = s.beats[s.index];
    if (choiceIdx < 0 || choiceIdx >= beat.choices.length) return null;
    final tone = beat.choices[choiceIdx].$2;
    String narrative;
    bool success;
    int delta;
    switch (tone) {
      case 'bold':
        if (_rng.nextInt() % 100 < 55) {
          success = true;
          delta = 8;
          narrative = 'Audacious — and it comes off. The crowd rises.';
        } else {
          success = false;
          delta = -5;
          narrative = 'Audacious — and it fails. Groans around the ground.';
        }
      case 'selfless':
        success = true;
        delta = 3;
        narrative = 'The right pass. The move keeps flowing.';
      default:
        success = true;
        delta = 2;
        narrative = 'Composed. Simple, effective, done well.';
    }
    s.playerOutput = (s.playerOutput + delta).clamp(0, 100);
    final output = s.playerOutput;
    s.index++;
    if (s.index >= s.beats.length) {
      final bonus = ((output - 50) / 10).round();
      final result = _playCurrentRound(outputBonus: bonus);
      _session = null;
      return BeatOutcomeDto(
        success: success,
        outcome_text: narrative,
        output_delta: delta,
        goal_for: false,
        goal_against: false,
        yellow_card: false,
        red_card: false,
        player_output: output,
        goals_for: result.goals_for,
        goals_against: result.goals_against,
        is_complete: true,
        final_result: result,
        game_state: _snapshot(),
      );
    }
    return BeatOutcomeDto(
      success: success,
      outcome_text: narrative,
      output_delta: delta,
      goal_for: false,
      goal_against: false,
      yellow_card: false,
      red_card: false,
      player_output: output,
      goals_for: 0,
      goals_against: 0,
      is_complete: false,
      next_beat: _activeBeat(),
    );
  }

  @override
  Future<List<TableRowDto>> getTable() async {
    final entries = _table.entries.toList()
      ..sort((x, y) {
        final c = y.value.pts.compareTo(x.value.pts);
        if (c != 0) return c;
        final gd = (y.value.gf - y.value.ga).compareTo(x.value.gf - x.value.ga);
        if (gd != 0) return gd;
        return y.value.gf.compareTo(x.value.gf);
      });
    return [
      for (var i = 0; i < entries.length; i++)
        TableRowDto(
          position: i + 1,
          club_name: _clubs[entries[i].key].name,
          played: entries[i].value.played,
          won: entries[i].value.won,
          drawn: entries[i].value.drawn,
          lost: entries[i].value.lost,
          goals_for: entries[i].value.gf,
          goals_against: entries[i].value.ga,
          points: entries[i].value.pts,
          is_player_club: entries[i].key == _clubId,
        ),
    ];
  }

  @override
  Future<GoatGameState> applySeasonEnd() async {
    _checkSession('apply_season_end');
    if (!_seasonComplete) throw StateError('The season is not complete yet.');
    final table = await getTable();
    final events = <String>[];
    if (table.first.is_player_club) {
      _careerTrophies++;
      events.add('CHAMPIONS. ${_clubs[_clubId].name} lift the title.');
    } else {
      final champ = table.first.club_name;
      events.add('$champ take the title. ${_clubs[_clubId].name} finish '
          '${_ordinal(table.firstWhere((r) => r.is_player_club).position)}.');
    }
    events.add('Season tally: $_seasonGoals goals, $_seasonAssists assists.');
    if (_age + 1 >= _retireAge) {
      _isRetired = true;
      events.add('The body has decided. This was the final season.');
    }
    _lastEvents = events;
    return _snapshot();
  }

  @override
  Future<List<AwardDto>> getSeasonAwards() async {
    final avgOutput = _apps == 0 ? 0 : _outputSum ~/ _apps;
    final bootWinner = _seasonGoals >= 8;
    final poyWinner = avgOutput >= 65;
    return [
      AwardDto(
        award_name: 'Player of the Year',
        winner_name: poyWinner ? _playerName : 'L. Brandt',
        runner_up: poyWinner ? 'L. Brandt' : _playerName,
        pc_won: poyWinner,
        pc_score: avgOutput,
        winner_score: poyWinner ? avgOutput : 71,
      ),
      AwardDto(
        award_name: 'Golden Boot',
        winner_name: bootWinner ? _playerName : 'M. Okafor',
        runner_up: bootWinner ? 'M. Okafor' : _playerName,
        pc_won: bootWinner,
        pc_score: _seasonGoals,
        winner_score: bootWinner ? _seasonGoals : _rng.range(14, 19),
      ),
    ];
  }

  @override
  Future<LegacyDto> getLegacy() async {
    final avgOutput = _apps == 0 ? 50 : _outputSum ~/ _apps;
    final axes = [
      LegacyAxisDto(name: 'Winning', value: (_careerTrophies * 20).clamp(0, 100)),
      LegacyAxisDto(name: 'Accolades', value: (_careerTrophies * 12).clamp(0, 100)),
      LegacyAxisDto(name: 'Output', value: (_careerGoals * 4).clamp(0, 100)),
      LegacyAxisDto(name: 'Longevity', value: ((_seasonNumber - 1) * 8).clamp(0, 100)),
      LegacyAxisDto(name: 'Decisive Moments', value: (avgOutput - 40).clamp(0, 100)),
      LegacyAxisDto(name: 'Loyalty', value: (_seasonsAtClub * 12).clamp(0, 100)),
      LegacyAxisDto(name: 'Icon', value: ((_lifestyle == 2 ? 30 : 10) + _careerTrophies * 5).clamp(0, 100)),
      LegacyAxisDto(name: 'Rival', value: 0),
    ];
    int ax(String name) => axes.firstWhere((a) => a.name == name).value;
    int rank(List<String> ws) =>
        (ws.map(ax).reduce((a, b) => a + b) / ws.length).round();
    final schools = [
      ('The Statisticians', 'The numbers are the argument.', rank(['Output', 'Winning', 'Accolades'])),
      ('The Romantics', 'Greatness is a feeling, not a spreadsheet.', rank(['Icon', 'Decisive Moments', 'Loyalty'])),
      ('The Purists', 'Longevity and loyalty above all.', rank(['Longevity', 'Loyalty', 'Icon'])),
      ('The Rivals', 'You are who you beat.', rank(['Rival', 'Winning', 'Decisive Moments'])),
    ]..sort((a, b) => b.$3.compareTo(a.$3));
    return LegacyDto(
      axes: axes,
      rankings: [
        for (var i = 0; i < schools.length; i++)
          SchoolRankingDto(
            school_name: schools[i].$1,
            school_tagline: schools[i].$2,
            score: schools[i].$3,
            rank: i + 1,
            total: schools.length,
          ),
      ],
      reputation_label: _careerTrophies >= 3
          ? 'Club Legend'
          : _careerTrophies >= 1
              ? 'Fan Favourite'
              : 'Prospect',
      sporting_rep: (40 + _careerTrophies * 10).clamp(0, 100),
      character_rep: _agitated ? 35 : 55,
      club_fan_rep: (50 + _seasonsAtClub * 5).clamp(0, 100),
    );
  }

  @override
  Future<List<TransferOfferDto>> getTransferOffers() async {
    if (_offersCache != null) return _offersCache!;
    final floor = _agitated ? _ovr - 25 : _ovr - 5;
    final candidates = _clubs
        .where((c) => c.id != _clubId && c.prestige >= floor)
        .toList()
      ..sort((a, b) => b.prestige.compareTo(a.prestige));
    _offersCache = [
      for (var i = 0; i < candidates.length && i < 3; i++)
        TransferOfferDto(
          club_id: candidates[i].id,
          club_name: candidates[i].name,
          div_name: 'Premier Division',
          wage: candidates[i].prestige * 100000,
          length: 3,
          strength: candidates[i].prestige,
        ),
    ];
    return _offersCache!;
  }

  @override
  Future<GoatGameState> acceptTransfer(int clubId, int wage, int length) async {
    _checkSession('accept_transfer');
    final name = _clubs[clubId].name;
    _clubId = clubId;
    _wageAnnual = wage;
    _contractSeasonsLeft = length;
    _seasonsAtClub = 0;
    _offersCache = null;
    _agitated = false;
    _lastEvents = ['$_playerName signs for $name.'];
    return _snapshot();
  }

  @override
  Future<GoatGameState> agitateForTransfer() async {
    _checkSession('agitate_for_transfer');
    _agitated = true;
    _offersCache = null;
    _lastEvents = [
      '$_playerName goes public: "I need a new challenge." '
          'The dressing room is not amused.',
    ];
    return _snapshot();
  }

  @override
  Future<GoatGameState> startNextSeason() async {
    _checkSession('start_next_season');
    if (_isRetired) throw StateError('The player has retired.');
    if (!_seasonComplete) throw StateError('The season is not complete yet.');
    _savings += _wageAnnual;
    _contractSeasonsLeft = (_contractSeasonsLeft - 1).clamp(0, 99);
    _seasonNumber++;
    _seasonsAtClub++;
    _age++;
    _weekIndex = 0;
    _trainingDone = false;
    _seasonGoals = _seasonAssists = _outputSum = _apps = 0;
    _offersCache = null;
    _agitated = false;
    _table = {for (final c in _clubs) c.id: _Row()};
    // Ageing: past 30 the body closes in on the potential ceiling.
    if (_age > 30) {
      _attrs = [
        for (final a in _attrs)
          AttrDto(
            attr_id: a.attr_id,
            name: a.name,
            family: a.family,
            current: a.family == 'physical'
                ? (a.current - 1).clamp(1, 100)
                : a.current,
            potential: (a.potential - 1).clamp(1, 100),
          ),
      ];
    }
    _energy = 90;
    _lastEvents = ['Season $_seasonNumber begins. Age $_age.'];
    return _snapshot();
  }

  @override
  Future<bool> saveGame(String path) async {
    try {
      final json = jsonEncode({
        'version': 1,
        'seed': _seed,
        'rng': _rng.state,
        'clubs': [for (final c in _clubs) [c.name, c.nation, c.prestige]],
        'rounds': [
          for (final r in _rounds) [for (final m in r) [m.$1, m.$2]],
        ],
        'table': {
          for (final e in _table.entries)
            '${e.key}': [e.value.played, e.value.won, e.value.drawn, e.value.lost, e.value.gf, e.value.ga, e.value.pts],
        },
        'player': {
          'name': _playerName,
          'nationality': _nationality,
          'position': _position,
          'club_id': _clubId,
          'age': _age,
          'energy': _energy,
          'form': _form,
          'injury_weeks': _injuryWeeks,
          'intensity': _intensity,
          'intensity_total': _intensityTotal,
          'weeks_trained': _weeksTrained,
          'routine': _routineAttrIds,
          'wage_annual': _wageAnnual,
          'savings': _savings,
          'contract_seasons_left': _contractSeasonsLeft,
        },
        'attrs': [for (final a in _attrs) a.toJson()],
        'roles': [for (final r in _roles) [r.name, r.rating, r.familiarity]],
        'calendar': {
          'season': _seasonNumber,
          'week': _weekIndex,
          'training_done': _trainingDone,
          'retired': _isRetired,
        },
        'stats': {
          'season_goals': _seasonGoals,
          'season_assists': _seasonAssists,
          'output_sum': _outputSum,
          'apps': _apps,
          'career_goals': _careerGoals,
          'career_assists': _careerAssists,
          'seasons_at_club': _seasonsAtClub,
          'trophies': _careerTrophies,
        },
      });
      await persistenceWrite(path, json);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<GoatGameState?> loadGame(String path) async {
    try {
      final raw = await persistenceRead(path);
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (j['version'] != 1) return null;
      _seed = j['seed'] as int;
      _rng = _Lcg(j['rng'] as int);
      _clubs = [
        for (var i = 0; i < (j['clubs'] as List).length; i++)
          _Club(i, j['clubs'][i][0] as String, j['clubs'][i][1] as String,
              j['clubs'][i][2] as int),
      ];
      _rounds = [
        for (final r in j['rounds'] as List)
          [for (final m in r as List) (m[0] as int, m[1] as int)],
      ];
      _table = {
        for (final e in (j['table'] as Map).entries)
          int.parse(e.key as String): _Row.fromList((e.value as List).cast<int>()),
      };
      final p = j['player'] as Map<String, dynamic>;
      _playerName = p['name'] as String;
      _position = p['position'] as int;
      _clubId = p['club_id'] as int;
      _nationality = p['nationality'] as String? ?? _clubs[_clubId].nation;
      _age = p['age'] as int;
      _energy = p['energy'] as int;
      _form = p['form'] as int;
      _injuryWeeks = p['injury_weeks'] as int;
      _intensity = p['intensity'] as int;
      _intensityTotal = p['intensity_total'] as int;
      _weeksTrained = p['weeks_trained'] as int;
      _routineAttrIds = (p['routine'] as List).cast<int>();
      _wageAnnual = p['wage_annual'] as int;
      _savings = p['savings'] as int;
      _contractSeasonsLeft = p['contract_seasons_left'] as int;
      _attrs = [
        for (final a in j['attrs'] as List)
          AttrDto.fromJson((a as Map).cast<String, dynamic>()),
      ];
      _roles = [
        for (final r in j['roles'] as List)
          RoleDto(
              name: r[0] as String,
              rating: r[1] as int,
              familiarity: r[2] as String),
      ];
      final c = j['calendar'] as Map<String, dynamic>;
      _seasonNumber = c['season'] as int;
      _weekIndex = c['week'] as int;
      _trainingDone = c['training_done'] as bool;
      _isRetired = c['retired'] as bool;
      final s = j['stats'] as Map<String, dynamic>;
      _seasonGoals = s['season_goals'] as int;
      _seasonAssists = s['season_assists'] as int;
      _outputSum = s['output_sum'] as int;
      _apps = s['apps'] as int;
      _careerGoals = s['career_goals'] as int;
      _careerAssists = s['career_assists'] as int;
      _seasonsAtClub = s['seasons_at_club'] as int;
      _careerTrophies = s['trophies'] as int;
      _session = null;
      _offersCache = null;
      _lastEvents = ['Save loaded. Season $_seasonNumber, week ${_weekIndex + 1}.'];
      return _snapshot();
    } catch (_) {
      return null; // missing/corrupt: report it, don't retry or patch
    }
  }

  @override
  Future<GoatGameState> retire() async {
    _isRetired = true;
    _lastEvents = ['$_playerName announces his retirement.'];
    return _snapshot();
  }

  static String _ordinal(int n) => switch (n) {
        1 => '1st',
        2 => '2nd',
        3 => '3rd',
        _ => '${n}th',
      };
}

// ------------------------------------------------------------- internals

class _Lcg {
  int state;
  _Lcg(this.state);
  int nextInt() {
    state = (state * 1103515245 + 12345) & 0x7fffffff;
    return state;
  }

  double nextDouble() => nextInt() / 0x7fffffff;
  int range(int lo, int hi) => lo + nextInt() % (hi - lo + 1);
}

class _Club {
  final int id;
  final String name;
  final String nation;
  final int prestige;
  const _Club(this.id, this.name, this.nation, this.prestige);
}

class _Row {
  int played = 0, won = 0, drawn = 0, lost = 0, gf = 0, ga = 0, pts = 0;
  static _Row fromList(List<int> l) => _Row()
    ..played = l[0]
    ..won = l[1]
    ..drawn = l[2]
    ..lost = l[3]
    ..gf = l[4]
    ..ga = l[5]
    ..pts = l[6];
}

class _Choice {
  final String text;
  final List<String> tags;
  const _Choice(this.text, this.tags);
}

class _Beat {
  final String id;
  final String text;
  final List<(String, String)> choices; // (label, tone)
  const _Beat(this.id, this.text, this.choices);
}

class _Session {
  final List<_Beat> beats;
  int index = 0;
  int playerOutput;
  _Session(this.beats, {required this.playerOutput});
}

/// Used when no beat library has been loaded (mirrors the bridge's
/// `include_str!` embedded fallback — matches work even with zero setup).
const _fallbackBeats = [
  _Beat('fallback_chance', 'A half-chance opens up on the edge of the box.', [
    ('Hit it first time', 'bold'),
    ('Take a touch and place it', 'calm'),
    ('Look for the cutback', 'selfless'),
  ]),
  _Beat('fallback_press', 'Their defender dawdles on the ball.', [
    ('Sprint to press him', 'bold'),
    ('Hold your shape', 'calm'),
    ('Show him onto his weak foot', 'selfless'),
  ]),
  _Beat('fallback_late', 'Stoppage time. One last attack.', [
    ('Demand the ball', 'bold'),
    ('Keep it simple', 'calm'),
    ('Make the decoy run', 'selfless'),
  ]),
];
