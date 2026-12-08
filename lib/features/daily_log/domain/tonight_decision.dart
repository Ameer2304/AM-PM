import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/product_alternatives.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Read-only summary explaining what to use tonight and why (`AMPM-078`),
/// combining weekly schedule, single-day overrides, irritation mode, and
/// paused/finished/expired product alternatives (`AMPM-077`).
class TonightDecision {
  final String headline;
  final String summary;
  final List<String> reasons;
  final List<ProductAlternativeSuggestion> pmAlternatives;

  const TonightDecision({
    required this.headline,
    required this.summary,
    required this.reasons,
    required this.pmAlternatives,
  });
}

/// Pure-Dart builder for the Today screen's "Tonight" decision card.
class TonightDecisionBuilder {
  static const int _maxSummarySteps = 4;

  /// Formats a single [ProductAlternativeSuggestion] as a plain-English line.
  static String formatAlternativeLine(ProductAlternativeSuggestion suggestion) {
    final name = suggestion.product.name;
    if (suggestion.reason == UnavailableReason.expired) {
      if (suggestion.hasAlternatives) {
        return '$name is expired and excluded — try ${suggestion.formattedAlternatives} from your shelf.';
      }
      return '$name is expired and excluded.';
    }
    final statusWord = suggestion.reason.label.toLowerCase();
    if (suggestion.hasAlternatives) {
      return '$name is $statusWord — try ${suggestion.formattedAlternatives} from your shelf.';
    }
    return '$name is $statusWord — no owned alternative on shelf.';
  }

  /// Builds a concise Morning note for any AM-applicable paused, finished, or
  /// expired products, or `null` when none apply.
  static String? morningAlternativesNote(
    List<ProductAlternativeSuggestion> dayAlternatives,
  ) {
    final amOnly = [
      for (final s in dayAlternatives)
        if (s.appliesToAm) formatAlternativeLine(s),
    ];
    if (amOnly.isEmpty) return null;
    return amOnly.join('\n');
  }

  static String _summarizeSteps(List<RoutineStep> steps) {
    if (steps.isEmpty) return 'No night products scheduled tonight.';
    final shown = steps.take(_maxSummarySteps).map((s) => s.product.name).toList();
    final remaining = steps.length - shown.length;
    final countLabel =
        '${steps.length} ${steps.length == 1 ? 'step' : 'steps'}';
    final names = shown.join(' -> ');
    if (remaining > 0) {
      return '$countLabel: $names (+$remaining more)';
    }
    return '$countLabel: $names';
  }

  static TonightDecision build({
    required DayRoutine plannedDay,
    required DayRoutine effectiveDay,
    required List<SkinCareProduct> shelf,
    required DateTime today,
    IrritationMode? irritationMode,
    DaySlotOverrides? todayOverride,
    List<ProductAlternativeSuggestion>? dayAlternatives,
  }) {
    final isIrritationActive =
        irritationMode != null && irritationMode.isActiveOn(today);
    final isGentleRestart =
        irritationMode != null && irritationMode.isInGentleRestartOn(today);
    final nightOverride = todayOverride?.night;
    final isNightSkipped = nightOverride == SlotOverride.skipSlot;

    final allAlternatives = dayAlternatives ??
        ProductAlternativesFinder.findForDay(
          shelf: shelf,
          effectiveDay: effectiveDay,
          today: today,
          isIrritationActive: isIrritationActive,
        );
    final pmAlternatives = [
      for (final s in allAlternatives)
        if (s.appliesToPm) s,
    ];

    final reasons = <String>[];

    if (isNightSkipped) {
      reasons.add("You chose to skip tonight's routine.");
      if (isIrritationActive) {
        final dayNum = irritationMode.dayNumberOn(today);
        reasons.add(
          dayNum != null
              ? 'Irritation mode (day $dayNum of ${irritationMode.durationDays}) is also active.'
              : 'Irritation mode is also active.',
        );
      }
      return TonightDecision(
        headline: 'Tonight: Skipped',
        summary: 'Night routine is skipped for today (streak-neutral).',
        reasons: List<String>.unmodifiable(reasons),
        pmAlternatives: List<ProductAlternativeSuggestion>.unmodifiable(
          pmAlternatives,
        ),
      );
    }

    var explainedNightType = false;

    if (isIrritationActive) {
      final dayNum = irritationMode.dayNumberOn(today);
      reasons.add(
        dayNum != null
            ? 'Irritation mode (day $dayNum of ${irritationMode.durationDays}) pauses strong actives and keeps gentle steps.'
            : 'Irritation mode pauses strong actives and keeps gentle steps.',
      );
      explainedNightType = true;
    } else if (isGentleRestart) {
      final wasCapped = nightOverride == null &&
          plannedDay.pmLabel != effectiveDay.pmLabel &&
          effectiveDay.pmLabel == 'Rest night';
      if (wasCapped) {
        reasons.add(
          "Gentle restart capped tonight's ${plannedDay.pmLabel.toLowerCase()} to a rest night.",
        );
        explainedNightType = true;
      } else {
        reasons.add('Gentle restart window is active after irritation mode.');
      }
    }

    if (nightOverride == SlotOverride.skipActive) {
      reasons.add(
        "You skipped tonight's strong active or mask; gentle steps stay.",
      );
      explainedNightType = true;
    } else if (nightOverride != null && nightOverride.isSwap) {
      reasons.add(
        'Swapped tonight from ${plannedDay.pmLabel} to ${effectiveDay.pmLabel}.',
      );
      explainedNightType = true;
    }

    if (!explainedNightType) {
      switch (effectiveDay.pmLabel) {
        case 'Retinol night':
          reasons.add(
            'Scheduled retinol night from your weekly plan (kept separate from AHA).',
          );
          break;
        case 'AHA night':
          reasons.add(
            'Scheduled AHA night from your weekly plan (kept separate from retinol).',
          );
          break;
        case 'Mask night':
          reasons.add(
            'Scheduled mask night on a rest night (no strong actives).',
          );
          break;
        default:
          reasons.add(
            'Rest night between strong-active nights to keep your routine gentle.',
          );
      }
    }

    for (final suggestion in pmAlternatives) {
      reasons.add(formatAlternativeLine(suggestion));
    }

    return TonightDecision(
      headline: 'Tonight: ${effectiveDay.pmLabel}',
      summary: _summarizeSteps(effectiveDay.pm),
      reasons: List<String>.unmodifiable(reasons),
      pmAlternatives: List<ProductAlternativeSuggestion>.unmodifiable(
        pmAlternatives,
      ),
    );
  }
}
