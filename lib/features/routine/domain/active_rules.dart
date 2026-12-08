import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Severity level for an active-ingredient interaction rule (`AMPM-009` / `AMPM-015`).
enum ActiveRuleLevel {
  block('Block'),
  caution('Caution'),
  tip('Tip');

  final String label;
  const ActiveRuleLevel(this.label);
}

/// Evidence strength for a data-driven compatibility rule (`AMPM-015`).
enum RuleEvidenceLevel {
  verified('Verified'),
  precaution('Precaution'),
  insufficientEvidence('Limited evidence');

  final String label;
  const RuleEvidenceLevel(this.label);
}

/// Data-driven compatibility rule for an active pair or single active (`AMPM-015`).
class ActiveCompatibilityRule {
  final String id;
  final ActiveIngredient primary;
  final ActiveIngredient? secondary;
  final bool? morningOnly;
  final ActiveRuleLevel level;
  final RuleEvidenceLevel evidence;
  final String title;
  final String reason;
  final String source;

  const ActiveCompatibilityRule({
    required this.id,
    required this.primary,
    this.secondary,
    this.morningOnly,
    required this.level,
    required this.evidence,
    required this.title,
    required this.reason,
    required this.source,
  });

  bool matches(Set<ActiveIngredient> actives, {required bool isMorning}) {
    if (morningOnly == true && !isMorning) return false;
    if (morningOnly == false && isMorning) return false;
    if (!actives.contains(primary)) return false;
    if (secondary != null && !actives.contains(secondary)) return false;
    return true;
  }

  bool matchesPair(ActiveIngredient a, ActiveIngredient b) {
    if (secondary == null) return false;
    return (primary == a && secondary == b) ||
        (primary == b && secondary == a);
  }

  ActiveRuleNotice toNotice() => ActiveRuleNotice(
        level: level,
        title: title,
        detail: reason,
        evidence: evidence,
        source: source,
      );
}

/// Verified & precaution pair-by-pair active compatibility matrix (`AMPM-015`).
/// Informational guidelines only — never medical advice.
const List<ActiveCompatibilityRule> kActiveCompatibilityRules = [
  ActiveCompatibilityRule(
    id: 'retinol_aha',
    primary: ActiveIngredient.retinol,
    secondary: ActiveIngredient.aha,
    level: ActiveRuleLevel.block,
    evidence: RuleEvidenceLevel.verified,
    title: 'Retinol + AHA together',
    reason:
        'Avoid using retinol and AHA in the same routine to reduce barrier irritation risk.',
    source: 'AM/PM Routine Rules & dermatology retinoid/exfoliant guidance',
  ),
  ActiveCompatibilityRule(
    id: 'retinol_bpo',
    primary: ActiveIngredient.retinol,
    secondary: ActiveIngredient.benzoylPeroxide,
    level: ActiveRuleLevel.block,
    evidence: RuleEvidenceLevel.verified,
    title: 'Retinol + Benzoyl peroxide',
    reason:
        'Benzoyl peroxide can reduce retinol stability and increase dryness. Use in separate routines (e.g. AM vs PM or alternate nights).',
    source: 'AAD acne therapy & retinoid oxidation guidance',
  ),
  ActiveCompatibilityRule(
    id: 'aha_bha',
    primary: ActiveIngredient.aha,
    secondary: ActiveIngredient.bha,
    level: ActiveRuleLevel.caution,
    evidence: RuleEvidenceLevel.precaution,
    title: 'AHA + BHA together',
    reason:
        'Layering both exfoliating acids in one routine increases irritation risk. Space them out if your skin feels sensitive.',
    source: 'Dermatology barrier-irritation precaution',
  ),
  ActiveCompatibilityRule(
    id: 'retinol_bha',
    primary: ActiveIngredient.retinol,
    secondary: ActiveIngredient.bha,
    level: ActiveRuleLevel.caution,
    evidence: RuleEvidenceLevel.precaution,
    title: 'Retinol + BHA together',
    reason:
        'Using BHA on a retinol night can be drying. Consider alternating nights if you notice sensitivity.',
    source: 'Dermatology barrier-irritation precaution',
  ),
  ActiveCompatibilityRule(
    id: 'vitc_aha',
    primary: ActiveIngredient.vitaminC,
    secondary: ActiveIngredient.aha,
    level: ActiveRuleLevel.caution,
    evidence: RuleEvidenceLevel.precaution,
    title: 'Vitamin C + AHA',
    reason:
        'Combining vitamin C with AHA can sting on sensitive skin. Using vitamin C in AM and acids at night is often gentler.',
    source: 'Low-pH layering irritation precaution',
  ),
  ActiveCompatibilityRule(
    id: 'vitc_bha',
    primary: ActiveIngredient.vitaminC,
    secondary: ActiveIngredient.bha,
    level: ActiveRuleLevel.caution,
    evidence: RuleEvidenceLevel.precaution,
    title: 'Vitamin C + BHA',
    reason:
        'Combining vitamin C with BHA can sting on sensitive skin. Using vitamin C in AM and acids at night is often gentler.',
    source: 'Low-pH layering irritation precaution',
  ),
  ActiveCompatibilityRule(
    id: 'bpo_aha',
    primary: ActiveIngredient.benzoylPeroxide,
    secondary: ActiveIngredient.aha,
    level: ActiveRuleLevel.caution,
    evidence: RuleEvidenceLevel.precaution,
    title: 'Benzoyl peroxide + AHA',
    reason:
        'Using benzoyl peroxide with AHA in the same routine can be drying; watch for irritation.',
    source: 'Additive dryness & irritation precaution',
  ),
  ActiveCompatibilityRule(
    id: 'bpo_bha',
    primary: ActiveIngredient.benzoylPeroxide,
    secondary: ActiveIngredient.bha,
    level: ActiveRuleLevel.caution,
    evidence: RuleEvidenceLevel.precaution,
    title: 'Benzoyl peroxide + BHA',
    reason:
        'Using benzoyl peroxide with BHA in the same routine can be drying; watch for irritation.',
    source: 'Additive dryness & irritation precaution',
  ),
  ActiveCompatibilityRule(
    id: 'vitc_bpo',
    primary: ActiveIngredient.vitaminC,
    secondary: ActiveIngredient.benzoylPeroxide,
    level: ActiveRuleLevel.caution,
    evidence: RuleEvidenceLevel.insufficientEvidence,
    title: 'Vitamin C + Benzoyl peroxide',
    reason:
        'Benzoyl peroxide may oxidize vitamin C if layered immediately, though clinical evidence is limited. Separating AM/PM is a simple precaution.',
    source: 'Formulation oxidation hypothesis (limited clinical evidence)',
  ),
  ActiveCompatibilityRule(
    id: 'vitc_niacinamide',
    primary: ActiveIngredient.vitaminC,
    secondary: ActiveIngredient.niacinamide,
    level: ActiveRuleLevel.tip,
    evidence: RuleEvidenceLevel.verified,
    title: 'Vitamin C + Niacinamide',
    reason:
        'Modern vitamin C and niacinamide formulas are generally safe to layer together unless your skin is sensitive.',
    source: 'Cosmetic chemistry formulation stability consensus',
  ),
  ActiveCompatibilityRule(
    id: 'vitc_morning',
    primary: ActiveIngredient.vitaminC,
    morningOnly: true,
    level: ActiveRuleLevel.tip,
    evidence: RuleEvidenceLevel.verified,
    title: 'Vitamin C in Morning',
    reason: 'Vitamin C works well in the morning underneath daily sunscreen.',
    source: 'Antioxidant + daily sunscreen pairing guidance',
  ),
  ActiveCompatibilityRule(
    id: 'azelaic_gentle',
    primary: ActiveIngredient.azelaicAcid,
    level: ActiveRuleLevel.tip,
    evidence: RuleEvidenceLevel.verified,
    title: 'Azelaic acid pairing',
    reason:
        'Azelaic acid is generally gentle and pairs well with daily sunscreen.',
    source: 'AM/PM Routine Rules & dermatology tone-evening guidance',
  ),
  ActiveCompatibilityRule(
    id: 'tranexamic_gentle',
    primary: ActiveIngredient.tranexamicAcid,
    level: ActiveRuleLevel.tip,
    evidence: RuleEvidenceLevel.verified,
    title: 'Tranexamic acid pairing',
    reason:
        'Tranexamic acid is generally gentle and pairs well with daily sunscreen.',
    source: 'AM/PM Routine Rules & dermatology tone-evening guidance',
  ),
];

/// Plain-English active interaction notice with a [level], [evidence] strength,
/// and [source] reference. Informational guidelines only — not medical advice.
class ActiveRuleNotice {
  final ActiveRuleLevel level;
  final String title;
  final String detail;
  final RuleEvidenceLevel evidence;
  final String source;

  const ActiveRuleNotice({
    required this.level,
    required this.title,
    required this.detail,
    this.evidence = RuleEvidenceLevel.precaution,
    this.source = '',
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ActiveRuleNotice &&
        other.level == level &&
        other.title == title &&
        other.detail == detail &&
        other.evidence == evidence &&
        other.source == source;
  }

  @override
  int get hashCode => Object.hash(level, title, detail, evidence, source);
}

/// Pure-Dart evaluator for the data-driven active compatibility matrix
/// (`AMPM-009` + `AMPM-015`).
class ActiveRuleEvaluator {
  static Set<ActiveIngredient> _activesIn(List<RoutineStep> steps) => {
        for (final step in steps)
          if (step.type != ProductType.sunscreen) ...step.product.actives,
      };

  /// Looks up the direct pair-by-pair rule for [a] and [b], if any.
  static ActiveCompatibilityRule? ruleForPair(
    ActiveIngredient a,
    ActiveIngredient b, {
    List<ActiveCompatibilityRule> rules = kActiveCompatibilityRules,
  }) {
    for (final rule in rules) {
      if (rule.matchesPair(a, b)) return rule;
    }
    return null;
  }

  /// Evaluates a single AM or PM step list against [rules] for Block, Caution,
  /// and Tip notices.
  static List<ActiveRuleNotice> evaluateSlot(
    List<RoutineStep> steps, {
    required bool isMorning,
    List<ActiveCompatibilityRule> rules = kActiveCompatibilityRules,
  }) {
    final actives = _activesIn(steps);
    if (actives.isEmpty) return const [];

    final notices = <ActiveRuleNotice>[];
    for (final rule in rules) {
      if (rule.matches(actives, isMorning: isMorning)) {
        notices.add(rule.toNotice());
      }
    }
    notices.sort((a, b) => a.level.index.compareTo(b.level.index));
    return List<ActiveRuleNotice>.unmodifiable(notices);
  }

  /// Evaluates all days of [plan] and returns deduplicated notices ordered by
  /// severity (`Block` -> `Caution` -> `Tip`).
  static List<ActiveRuleNotice> evaluatePlan(
    RoutinePlan plan, {
    List<ActiveCompatibilityRule> rules = kActiveCompatibilityRules,
  }) {
    final seen = <ActiveRuleNotice>{};
    final collected = <ActiveRuleNotice>[];
    for (final day in plan.days.values) {
      for (final notice
          in evaluateSlot(day.am, isMorning: true, rules: rules)) {
        if (seen.add(notice)) collected.add(notice);
      }
      for (final notice
          in evaluateSlot(day.pm, isMorning: false, rules: rules)) {
        if (seen.add(notice)) collected.add(notice);
      }
    }
    collected.sort((a, b) => a.level.index.compareTo(b.level.index));
    return List<ActiveRuleNotice>.unmodifiable(collected);
  }
}
