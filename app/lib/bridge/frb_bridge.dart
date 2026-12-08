import '../src/rust/api.dart' as frb;

import 'bridge_api.dart';
import 'dtos.dart';

/// BridgeApi over the real flutter_rust_bridge bindings generated from
/// `goat-bridge` (see lib/src/rust/). Pure field-copy mapping — zero game
/// logic; every method is a thin forward to the generated `frb.*` fn.
///
/// Requires `RustLib.init()` to have completed (done in main.dart on
/// non-web platforms, or with an externalLibrary in tests).
class FrbBridge implements BridgeApi {
  @override
  Future<bool> hasActiveGame() => frb.hasActiveGame();

  @override
  Future<GoatGameState?> getState() async => _mapState(await frb.getState());

  @override
  Future<bool> loadBeatLibrary(String json) => frb.loadBeatLibrary(json: json);

  @override
  Future<List<ClubDto>> listClubs(int seed) async => [
        for (final c in await frb.listClubs(seed: BigInt.from(seed)))
          ClubDto(
            club_id: c.clubId,
            name: c.name,
            strength: c.strength,
            div_name: c.divName,
            div_idx: c.divIdx,
          ),
      ];

  @override
  Future<List<String>> listNationalities() => frb.listNationalities();

  @override
  Future<List<CreationRole>> listRolesForCreation() async => [
        for (final r in await frb.listRolesForCreation())
          (id: r.roleId, name: r.name),
      ];

  @override
  Future<GoatGameState> newGame(String playerName, int position, int clubId,
          int seed, int lifestyle, {int? primaryRole, String? nationality}) async =>
      _state(await frb.newGameWithNationality(
        nationality: nationality,
        playerName: playerName,
        position: position,
        clubId: clubId,
        seed: BigInt.from(seed),
        lifestyle: lifestyle,
        primaryRole: primaryRole,
      ));

  @override
  Future<List<AttrDto>> getAttributes() async => [
        for (final (i, a) in (await frb.getAttributes()).indexed)
          AttrDto(
            attr_id: i,
            name: a.name,
            current: a.current,
            potential: a.potential,
            family: a.family,
          ),
      ];

  @override
  Future<FamilyDto> getFamilies() async {
    final f = await frb.getFamilies();
    return FamilyDto(
      pace: f.pace,
      shooting: f.shooting,
      passing: f.passing,
      dribbling: f.dribbling,
      defending: f.defending,
      physical: f.physical,
    );
  }

  @override
  Future<List<RoleDto>> getRoles() async => [
        for (final r in await frb.getRoles())
          RoleDto(name: r.name, rating: r.rating, familiarity: r.familiarity),
      ];

  @override
  Future<List<PeerDto>> getPeers() async => [
        for (final p in await frb.getPeers())
          PeerDto(
            name: p.name,
            nationality: p.nationality,
            career_goals: p.careerGoals,
            career_matches: p.careerMatches,
            avg_output: p.avgOutput,
            titles: p.titles,
            is_rival: p.isRival,
          ),
      ];

  @override
  Future<GoatGameState> setRoutine(List<int> attrIds, int intensity) async =>
      _state(await frb.setRoutine(attrIds: attrIds, intensity: intensity));

  @override
  Future<GoatGameState> advanceWeek() async => _state(await frb.advanceWeek());

  @override
  Future<GoatGameState> advanceWeeks(int n) async =>
      _state(await frb.advanceWeeks(n: n));

  @override
  Future<(GoatGameState, MatchResultDto)> playRound(bool interactive) async {
    final (s, r) = await frb.playRound(interactive: interactive);
    return (_state(s), _match(r));
  }

  @override
  Future<ActiveBeatDto?> startInteractiveMatch() async =>
      _mapBeat(await frb.startInteractiveMatch());

  @override
  Future<BeatOutcomeDto?> makeBeatChoice(int choiceIdx) async {
    final o = await frb.makeBeatChoice(choiceIdx: choiceIdx);
    if (o == null) return null;
    return BeatOutcomeDto(
      success: o.success,
      outcome_text: o.outcomeText,
      output_delta: o.outputDelta,
      goal_for: o.goalFor,
      goal_against: o.goalAgainst,
      yellow_card: o.yellowCard,
      red_card: o.redCard,
      player_output: o.playerOutput,
      goals_for: o.goalsFor,
      goals_against: o.goalsAgainst,
      is_complete: o.isComplete,
      next_beat: _mapBeat(o.nextBeat),
      final_result: _mapMatch(o.finalResult),
      game_state: _mapState(o.gameState),
    );
  }

  @override
  Future<List<TableRowDto>> getTable() async => [
        for (final r in await frb.getTable())
          TableRowDto(
            position: r.position,
            club_name: r.clubName,
            played: r.played,
            won: r.won,
            drawn: r.drawn,
            lost: r.lost,
            goals_for: r.goalsFor,
            goals_against: r.goalsAgainst,
            points: r.points,
            is_player_club: r.isPlayerClub,
          ),
      ];

  @override
  Future<GoatGameState> applySeasonEnd() async =>
      _state(await frb.applySeasonEnd());

  @override
  Future<List<AwardDto>> getSeasonAwards() async => [
        for (final a in await frb.getSeasonAwards())
          AwardDto(
            award_name: a.awardName,
            winner_name: a.winnerName,
            runner_up: a.runnerUp,
            pc_won: a.pcWon,
            pc_score: a.pcScore,
            winner_score: a.winnerScore,
          ),
      ];

  @override
  Future<LegacyDto> getLegacy() async {
    final l = await frb.getLegacy();
    return LegacyDto(
      axes: [
        for (final a in l.axes) LegacyAxisDto(name: a.name, value: a.value),
      ],
      rankings: [
        for (final r in l.rankings)
          SchoolRankingDto(
            school_name: r.schoolName,
            school_tagline: r.schoolTagline,
            score: r.score,
            rank: r.rank,
            total: r.total,
          ),
      ],
      reputation_label: l.reputationLabel,
      sporting_rep: l.sportingRep,
      character_rep: l.characterRep,
      club_fan_rep: l.clubFanRep,
    );
  }

  @override
  Future<List<TransferOfferDto>> getTransferOffers() async => [
        for (final o in await frb.getTransferOffers())
          TransferOfferDto(
            club_id: o.clubId,
            club_name: o.clubName,
            div_name: o.divName,
            wage: o.wage,
            length: o.length,
            strength: o.strength,
          ),
      ];

  @override
  Future<GoatGameState> acceptTransfer(int clubId, int wage, int length) async =>
      _state(await frb.acceptTransfer(
          clubId: clubId, wage: wage, length: length));

  @override
  Future<GoatGameState> agitateForTransfer() async =>
      _state(await frb.agitateForTransfer());

  @override
  Future<GoatGameState> startNextSeason() async =>
      _state(await frb.startNextSeason());

  @override
  Future<bool> saveGame(String path) => frb.saveGame(path: path);

  @override
  Future<GoatGameState?> loadGame(String path) async =>
      _mapState(await frb.loadGame(path: path));

  @override
  Future<GoatGameState> retire() async => _state(await frb.retire());

  // ------------------------------------------------------ field-copy mapping

  static GoatGameState? _mapState(frb.GoatGameState? s) =>
      s == null ? null : _state(s);

  static GoatGameState _state(frb.GoatGameState s) => GoatGameState(
        player_name: s.playerName,
        age_years: s.ageYears,
        age_weeks_in_year: s.ageWeeksInYear,
        energy: s.energy,
        ovr: s.ovr,
        injury_weeks: s.injuryWeeks,
        position: s.position,
        club_name: s.clubName,
        div_name: s.divName,
        nationality: s.nationality,
        season_number: s.seasonNumber,
        season_round: s.seasonRound,
        rounds_per_season: s.roundsPerSeason,
        form: s.form,
        season_goals: s.seasonGoals,
        season_matches: s.seasonMatches,
        is_suspended: s.isSuspended,
        contract_seasons_left: s.contractSeasonsLeft,
        wage_annual: s.wageAnnual,
        savings: s.savings,
        power_ladder: s.powerLadder,
        yellow_cards_season: s.yellowCardsSeason,
        discipline_rep: s.disciplineRep,
        career_goals: s.careerGoals,
        career_matches: s.careerMatches,
        career_seasons: s.careerSeasons,
        league_titles: s.leagueTitles,
        player_of_year_wins: s.playerOfYearWins,
        sporting_rep: s.sportingRep,
        club_fan_rep: s.clubFanRep,
        character_rep: s.characterRep,
        lifestyle: s.lifestyle,
        is_retired: s.isRetired,
        has_rival: s.hasRival,
        rival_name: s.rivalName,
        routine_intensity: s.routineIntensity,
        routine_focus_attr_names: s.routineFocusAttrNames,
        last_events: s.lastEvents,
        calendar_week: s.calendarWeek,
        calendar_weeks: s.calendarWeeks,
        calendar_week_label: s.calendarWeekLabel,
        is_break_week: s.isBreakWeek,
        week_fixtures: [for (final f in s.weekFixtures) _fixture(f)],
        week_fixtures_played: s.weekFixturesPlayed,
        week_training_done: s.weekTrainingDone,
      );

  static WeekFixtureDto _fixture(frb.WeekFixtureDto f) => WeekFixtureDto(
        round: f.round,
        opponent: f.opponent,
        opp_strength: f.oppStrength,
        is_home: f.isHome,
        played: f.played,
        date: f.date,
      );

  static MatchResultDto? _mapMatch(frb.MatchResultDto? r) =>
      r == null ? null : _match(r);

  static MatchResultDto _match(frb.MatchResultDto r) => MatchResultDto(
        player_output: r.playerOutput,
        goals_for: r.goalsFor,
        goals_against: r.goalsAgainst,
        rating_label: r.ratingLabel,
        moments: r.moments,
        yellow_cards: r.yellowCards,
        red_card: r.redCard,
      );

  static ActiveBeatDto? _mapBeat(frb.ActiveBeatDto? b) =>
      b == null ? null : _beat(b);

  static ActiveBeatDto _beat(frb.ActiveBeatDto b) => ActiveBeatDto(
        beat_id: b.beatId,
        pitchZone: b.pitchZone,
        situation: b.situation,
        setup: b.setup,
        choices: [
          for (final c in b.choices)
            BeatChoiceDto(
              text: c.text,
              primary_attr: c.primaryAttr,
              difficulty: c.difficulty,
            ),
        ],
        minute: b.minute,
        player_output: b.playerOutput,
        goals_for: b.goalsFor,
        goals_against: b.goalsAgainst,
        stamina: b.stamina,
        beat_number: b.beatNumber,
        total_beats: b.totalBeats,
        opp_name: b.oppName,
      );
}
