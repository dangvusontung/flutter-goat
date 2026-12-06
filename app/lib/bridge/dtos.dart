// ignore_for_file: non_constant_identifier_names

/// Plain Dart DTOs mirroring the Rust bridge DTOs — authoritative reference:
/// docs/CLIENT-IMPL.md §5 in the goat-rust repo.
///
/// Field names are snake_case on purpose: they mirror the Rust DTOs so the
/// flutter_rust_bridge mapping in frb_bridge.dart is a field-by-field copy.
/// All numbers crossing the bridge boundary are integers — no floats in the
/// sim.
library;

/// The 8-way `PrimaryPosition` enum, sent to the bridge as its u8 index 0-7.
const List<String> kPositions = ['ST', 'W', 'WM', 'CAM', 'CM', 'DM', 'FB', 'CB'];

/// The one snapshot the app renders from (CLIENT-IMPL §5.1). Every mutating
/// bridge call returns a fresh one; treat it as the new truth, never cache
/// derived values.
class GoatGameState {
  final String player_name;
  final int age_years;
  final int age_weeks_in_year; // 0-51
  final int energy; // 0-100
  final int ovr; // best role rating 0-100
  final int injury_weeks; // 0 = healthy
  final int position; // u8 index into kPositions
  final String club_name;
  final String div_name;
  final String nationality;
  final int season_number; // 0 before first season
  final int season_round; // 0-indexed; >= rounds_per_season = season over
  final int rounds_per_season;
  final int form; // 0-100
  final int season_goals;
  final int season_matches;
  final bool is_suspended;
  final int contract_seasons_left; // 0 = out of contract
  final int wage_annual; // in-game currency units
  final int savings;
  final int power_ladder; // 0=none .. 4=full strike
  final int yellow_cards_season;
  final int discipline_rep; // 0=clean .. 100=enforcer
  final int career_goals;
  final int career_matches;
  final int career_seasons;
  final int league_titles;
  final int player_of_year_wins;
  final int sporting_rep; // 0-100
  final int club_fan_rep; // 0-100
  final int character_rep; // 0-100
  final int lifestyle; // 0=Pro 1=Balanced 2=Flashy (read-only)
  final bool is_retired;
  final bool has_rival;
  final String rival_name; // empty if no rival
  final int routine_intensity; // 0=Low 1=Medium 2=High
  final List<String> routine_focus_attr_names;

  /// Transient: overwritten by every advance. Read immediately, never cache.
  final List<String> last_events;

  final int calendar_week; // 0-indexed week within season
  final int calendar_weeks; // total weeks in a season
  final String calendar_week_label; // e.g. "Game Week 5 · Sep 2025"
  final bool is_break_week;
  final List<WeekFixtureDto> week_fixtures;
  final int week_fixtures_played;
  final bool week_training_done;

  const GoatGameState({
    required this.player_name,
    required this.age_years,
    required this.age_weeks_in_year,
    required this.energy,
    required this.ovr,
    required this.injury_weeks,
    required this.position,
    required this.club_name,
    required this.div_name,
    required this.nationality,
    required this.season_number,
    required this.season_round,
    required this.rounds_per_season,
    required this.form,
    required this.season_goals,
    required this.season_matches,
    required this.is_suspended,
    required this.contract_seasons_left,
    required this.wage_annual,
    required this.savings,
    required this.power_ladder,
    required this.yellow_cards_season,
    required this.discipline_rep,
    required this.career_goals,
    required this.career_matches,
    required this.career_seasons,
    required this.league_titles,
    required this.player_of_year_wins,
    required this.sporting_rep,
    required this.club_fan_rep,
    required this.character_rep,
    required this.lifestyle,
    required this.is_retired,
    required this.has_rival,
    required this.rival_name,
    required this.routine_intensity,
    required this.routine_focus_attr_names,
    required this.last_events,
    required this.calendar_week,
    required this.calendar_weeks,
    required this.calendar_week_label,
    required this.is_break_week,
    required this.week_fixtures,
    required this.week_fixtures_played,
    required this.week_training_done,
  });

  /// The gate that signals the season-end flow should begin (CLIENT-IMPL §3).
  bool get season_complete => season_round >= rounds_per_season;

  Map<String, dynamic> toJson() => {
        'player_name': player_name,
        'age_years': age_years,
        'age_weeks_in_year': age_weeks_in_year,
        'energy': energy,
        'ovr': ovr,
        'injury_weeks': injury_weeks,
        'position': position,
        'club_name': club_name,
        'div_name': div_name,
        'nationality': nationality,
        'season_number': season_number,
        'season_round': season_round,
        'rounds_per_season': rounds_per_season,
        'form': form,
        'season_goals': season_goals,
        'season_matches': season_matches,
        'is_suspended': is_suspended,
        'contract_seasons_left': contract_seasons_left,
        'wage_annual': wage_annual,
        'savings': savings,
        'power_ladder': power_ladder,
        'yellow_cards_season': yellow_cards_season,
        'discipline_rep': discipline_rep,
        'career_goals': career_goals,
        'career_matches': career_matches,
        'career_seasons': career_seasons,
        'league_titles': league_titles,
        'player_of_year_wins': player_of_year_wins,
        'sporting_rep': sporting_rep,
        'club_fan_rep': club_fan_rep,
        'character_rep': character_rep,
        'lifestyle': lifestyle,
        'is_retired': is_retired,
        'has_rival': has_rival,
        'rival_name': rival_name,
        'routine_intensity': routine_intensity,
        'routine_focus_attr_names': routine_focus_attr_names,
        'last_events': last_events,
        'calendar_week': calendar_week,
        'calendar_weeks': calendar_weeks,
        'calendar_week_label': calendar_week_label,
        'is_break_week': is_break_week,
        'week_fixtures': [for (final f in week_fixtures) f.toJson()],
        'week_fixtures_played': week_fixtures_played,
        'week_training_done': week_training_done,
      };

  factory GoatGameState.fromJson(Map<String, dynamic> j) => GoatGameState(
        player_name: j['player_name'] as String,
        age_years: j['age_years'] as int,
        age_weeks_in_year: j['age_weeks_in_year'] as int,
        energy: j['energy'] as int,
        ovr: j['ovr'] as int,
        injury_weeks: j['injury_weeks'] as int,
        position: j['position'] as int,
        club_name: j['club_name'] as String,
        div_name: j['div_name'] as String,
        nationality: j['nationality'] as String,
        season_number: j['season_number'] as int,
        season_round: j['season_round'] as int,
        rounds_per_season: j['rounds_per_season'] as int,
        form: j['form'] as int,
        season_goals: j['season_goals'] as int,
        season_matches: j['season_matches'] as int,
        is_suspended: j['is_suspended'] as bool,
        contract_seasons_left: j['contract_seasons_left'] as int,
        wage_annual: j['wage_annual'] as int,
        savings: j['savings'] as int,
        power_ladder: j['power_ladder'] as int,
        yellow_cards_season: j['yellow_cards_season'] as int,
        discipline_rep: j['discipline_rep'] as int,
        career_goals: j['career_goals'] as int,
        career_matches: j['career_matches'] as int,
        career_seasons: j['career_seasons'] as int,
        league_titles: j['league_titles'] as int,
        player_of_year_wins: j['player_of_year_wins'] as int,
        sporting_rep: j['sporting_rep'] as int,
        club_fan_rep: j['club_fan_rep'] as int,
        character_rep: j['character_rep'] as int,
        lifestyle: j['lifestyle'] as int,
        is_retired: j['is_retired'] as bool,
        has_rival: j['has_rival'] as bool,
        rival_name: j['rival_name'] as String,
        routine_intensity: j['routine_intensity'] as int,
        routine_focus_attr_names:
            (j['routine_focus_attr_names'] as List).cast<String>(),
        last_events: (j['last_events'] as List).cast<String>(),
        calendar_week: j['calendar_week'] as int,
        calendar_weeks: j['calendar_weeks'] as int,
        calendar_week_label: j['calendar_week_label'] as String,
        is_break_week: j['is_break_week'] as bool,
        week_fixtures: [
          for (final f in j['week_fixtures'] as List)
            WeekFixtureDto.fromJson((f as Map).cast<String, dynamic>()),
        ],
        week_fixtures_played: j['week_fixtures_played'] as int,
        week_training_done: j['week_training_done'] as bool,
      );
}

/// One scheduled match within the current calendar week (§5.2).
class WeekFixtureDto {
  final int round; // 0-indexed round index
  final String opponent;
  final int opp_strength; // 0-100
  final bool is_home;
  final bool played; // true if round < season_round
  final String date; // e.g. "Sat 16 Aug 2025"

  const WeekFixtureDto({
    required this.round,
    required this.opponent,
    required this.opp_strength,
    required this.is_home,
    required this.played,
    required this.date,
  });

  Map<String, dynamic> toJson() => {
        'round': round,
        'opponent': opponent,
        'opp_strength': opp_strength,
        'is_home': is_home,
        'played': played,
        'date': date,
      };

  factory WeekFixtureDto.fromJson(Map<String, dynamic> j) => WeekFixtureDto(
        round: j['round'] as int,
        opponent: j['opponent'] as String,
        opp_strength: j['opp_strength'] as int,
        is_home: j['is_home'] as bool,
        played: j['played'] as bool,
        date: j['date'] as String,
      );
}

/// A club in the world, for the new-game picker (§5.12).
class ClubDto {
  final int club_id; // pass to new_game()
  final String name;
  final int strength; // 0-100
  final String div_name;
  final int div_idx; // use for grouping in the picker

  const ClubDto({
    required this.club_id,
    required this.name,
    required this.strength,
    required this.div_name,
    required this.div_idx,
  });
}

/// One of the 30 sub-attributes (§5.3). [attr_id] is the index in the
/// get_attributes() list — pass it to set_routine().
class AttrDto {
  final int attr_id;
  final String name;
  final int current; // 1-99
  final int potential; // 1-99 ceiling
  final String family; // pace/shooting/passing/dribbling/defending/physical

  const AttrDto({
    required this.attr_id,
    required this.name,
    required this.current,
    required this.potential,
    required this.family,
  });

  Map<String, dynamic> toJson() => {
        'attr_id': attr_id,
        'name': name,
        'family': family,
        'current': current,
        'potential': potential,
      };

  factory AttrDto.fromJson(Map<String, dynamic> j) => AttrDto(
        attr_id: j['attr_id'] as int,
        name: j['name'] as String,
        family: j['family'] as String,
        current: j['current'] as int,
        potential: j['potential'] as int,
      );
}

/// The six derived family averages, each 1-99 (§5.4).
class FamilyDto {
  final int pace;
  final int shooting;
  final int passing;
  final int dribbling;
  final int defending;
  final int physical;

  const FamilyDto({
    required this.pace,
    required this.shooting,
    required this.passing,
    required this.dribbling,
    required this.defending,
    required this.physical,
  });

  Map<String, int> asMap() => {
        'pace': pace,
        'shooting': shooting,
        'passing': passing,
        'dribbling': dribbling,
        'defending': defending,
        'physical': physical,
      };
}

/// One of the 14 outfield roles, sorted by rating (§5.5).
typedef CreationRole = ({int id, String name});

class RoleDto {
  final String name;
  final int rating; // 0-99
  final String familiarity; // Natural/Competent/Awkward/Unfamiliar

  const RoleDto({
    required this.name,
    required this.rating,
    required this.familiarity,
  });
}

/// League table row (§5.6).
class TableRowDto {
  final int position; // 1-based rank
  final String club_name;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int goals_for;
  final int goals_against;
  final int points;
  final bool is_player_club;

  const TableRowDto({
    required this.position,
    required this.club_name,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.goals_for,
    required this.goals_against,
    required this.points,
    required this.is_player_club,
  });

  int get goal_difference => goals_for - goals_against;
}

/// Result of an auto-played round (§5.7).
class MatchResultDto {
  final int player_output; // 0-100 rating, shown separate from the scoreline
  final int goals_for; // team goals scored
  final int goals_against; // team goals conceded
  final String rating_label; // "★★★☆☆" style
  final List<String> moments; // up to 5 key moment strings
  final int yellow_cards;
  final bool red_card;

  const MatchResultDto({
    required this.player_output,
    required this.goals_for,
    required this.goals_against,
    required this.rating_label,
    required this.moments,
    required this.yellow_cards,
    required this.red_card,
  });
}

/// One live beat in an interactive match session (§5.8).
class ActiveBeatDto {
  final int? pitchZone;
  final String situation;
  final int beat_id; // placeholder (0); the situation is identified by setup
  final String setup; // situation description to render
  final List<BeatChoiceDto> choices; // 2-4 choices
  final int minute; // match clock minute 0-90
  final int player_output; // running output tally
  final int goals_for;
  final int goals_against;
  final int stamina; // 0-100
  final int beat_number; // 1-based
  final int total_beats;
  final String opp_name;

  const ActiveBeatDto({
    required this.beat_id,
    this.pitchZone,
    this.situation = "",
    required this.setup,
    required this.choices,
    required this.minute,
    required this.player_output,
    required this.goals_for,
    required this.goals_against,
    required this.stamina,
    required this.beat_number,
    required this.total_beats,
    required this.opp_name,
  });
}

/// One choice within a beat (§5.9). The choice index sent back to
/// make_beat_choice() is the index in ActiveBeatDto.choices.
class BeatChoiceDto {
  final String text;
  final String primary_attr; // attribute name governing this choice
  final int difficulty; // 0-100; higher = harder contest

  const BeatChoiceDto({
    required this.text,
    required this.primary_attr,
    required this.difficulty,
  });
}

/// Resolution of one beat choice (§5.10).
class BeatOutcomeDto {
  final bool success;
  final String outcome_text; // narrative result line
  final int output_delta; // change in player_output this beat
  final bool goal_for;
  final bool goal_against;
  final bool yellow_card;
  final bool red_card;
  final int player_output; // running total after this beat
  final int goals_for;
  final int goals_against;
  final bool is_complete; // match finished
  final ActiveBeatDto? next_beat; // non-null if !is_complete
  final MatchResultDto? final_result; // non-null if is_complete

  /// Fresh snapshot once the match completes (treat as the new truth).
  final GoatGameState? game_state;

  const BeatOutcomeDto({
    required this.success,
    required this.outcome_text,
    required this.output_delta,
    required this.goal_for,
    required this.goal_against,
    required this.yellow_card,
    required this.red_card,
    required this.player_output,
    required this.goals_for,
    required this.goals_against,
    required this.is_complete,
    this.next_beat,
    this.final_result,
    this.game_state,
  });
}

/// Season award (§5.13).
class AwardDto {
  final String award_name; // "Player of the Year" or "Golden Boot"
  final String winner_name; // may be the player
  final String runner_up; // may be empty
  final bool pc_won; // true if the player won this award
  final int pc_score; // player's score for this award
  final int winner_score;

  const AwardDto({
    required this.award_name,
    required this.winner_name,
    required this.runner_up,
    required this.pc_won,
    required this.pc_score,
    required this.winner_score,
  });
}

/// A transfer offer in the current window (§5.14). Accept with
/// accept_transfer(club_id, wage, length).
class TransferOfferDto {
  final int club_id;
  final String club_name;
  final String div_name;
  final int wage; // annual in-game wage
  final int length; // contract length in seasons
  final int strength; // club quality 0-100

  const TransferOfferDto({
    required this.club_id,
    required this.club_name,
    required this.div_name,
    required this.wage,
    required this.length,
    required this.strength,
  });
}

/// Legacy axes, school rankings, and reputation (§5.11). The schools are
/// presented disagreeing — never averaged into one number.
class LegacyDto {
  /// The 8 axes in order: Winning, Accolades, Output, Longevity,
  /// Decisive Moments, Loyalty, Icon, Rival.
  final List<LegacyAxisDto> axes;

  /// 4 school rankings. Schools never agree; show all four.
  final List<SchoolRankingDto> rankings;

  final String reputation_label; // e.g. "Club Legend"
  final int sporting_rep; // 0-100
  final int character_rep; // 0-100
  final int club_fan_rep; // 0-100

  const LegacyDto({
    required this.axes,
    required this.rankings,
    required this.reputation_label,
    required this.sporting_rep,
    required this.character_rep,
    required this.club_fan_rep,
  });

  Map<String, dynamic> toJson() => {
        'axes': [for (final a in axes) [a.name, a.value]],
        'rankings': [
          for (final r in rankings)
            [r.school_name, r.score, r.rank, r.total]
        ],
        'reputation_label': reputation_label,
        'sporting_rep': sporting_rep,
        'character_rep': character_rep,
        'club_fan_rep': club_fan_rep,
      };
}

class LegacyAxisDto {
  final String name;
  final int value; // 0-100

  const LegacyAxisDto({required this.name, required this.value});
}

class SchoolRankingDto {
  final String school_name;
  final String school_tagline;
  final int score; // 0-100
  final int rank; // rank N out of total pantheon members
  final int total;

  const SchoolRankingDto({
    required this.school_name,
    required this.school_tagline,
    required this.score,
    required this.rank,
    required this.total,
  });
}

/// One of the 8 generated peers in the cohort (§5.15).
class PeerDto {
  final String name;
  final String nationality;
  final int career_goals;
  final int career_matches;
  final int avg_output; // season average output
  final int titles;
  final bool is_rival; // true for the crystallised rival

  const PeerDto({
    required this.name,
    required this.nationality,
    required this.career_goals,
    required this.career_matches,
    required this.avg_output,
    required this.titles,
    required this.is_rival,
  });
}
