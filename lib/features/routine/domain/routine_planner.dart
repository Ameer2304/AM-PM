import 'package:am_pm/features/routine/domain/routine_engine.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Detail note applied to moisturizer steps moved before a retinol treatment.
const String retinolBufferStepNote = 'buffer';

/// Reorders PM [pmSteps] when [config.bufferRetinol] is enabled and the night
/// contains a retinol step: moves non-retinol moisturizer step(s) (in their
/// existing `id` order) to right before the retinol step and tags each with
/// [retinolBufferStepNote].
///
/// Returns [pmSteps] unchanged when buffering is off, on non-retinol nights,
/// or when no non-retinol moisturizer is present.
List<RoutineStep> applyRetinolBufferToSteps(
  List<RoutineStep> pmSteps,
  RoutineConfig config,
) {
  if (!config.bufferRetinol) return pmSteps;

  final hasRetinol = pmSteps.any(
    (step) => step.product.actives.contains(ActiveIngredient.retinol),
  );
  if (!hasRetinol) return pmSteps;

  final moisturizers = <RoutineStep>[];
  final others = <RoutineStep>[];
  for (final step in pmSteps) {
    if (step.type == ProductType.moisturizer &&
        !step.product.actives.contains(ActiveIngredient.retinol)) {
      moisturizers.add(
        RoutineStep(
          product: step.product,
          type: step.type,
          note: retinolBufferStepNote,
        ),
      );
    } else {
      others.add(step);
    }
  }
  if (moisturizers.isEmpty) return pmSteps;

  final retinolIndex = others.indexWhere(
    (step) => step.product.actives.contains(ActiveIngredient.retinol),
  );
  return List<RoutineStep>.unmodifiable(<RoutineStep>[
    ...others.sublist(0, retinolIndex),
    ...moisturizers,
    ...others.sublist(retinolIndex),
  ]);
}

/// Restores buffered moisturizer steps back to normal PM end-of-routine order
/// with no note (used when Irritation Mode or Skip Active removes retinol).
List<RoutineStep> unbufferPmSteps(List<RoutineStep> pmSteps) {
  final hasBuffered =
      pmSteps.any((step) => step.note == retinolBufferStepNote);
  if (!hasBuffered) return pmSteps;

  final others = <RoutineStep>[];
  final moisturizers = <RoutineStep>[];
  for (final step in pmSteps) {
    if (step.note == retinolBufferStepNote) {
      moisturizers.add(RoutineStep(product: step.product, type: step.type));
    } else {
      others.add(step);
    }
  }
  moisturizers.sort((a, b) => a.product.id.compareTo(b.product.id));
  return List<RoutineStep>.unmodifiable(<RoutineStep>[
    ...others,
    ...moisturizers,
  ]);
}

/// Applies optional retinol buffering to [day]'s PM steps (AM is never changed).
DayRoutine applyRetinolBufferToDay(DayRoutine day, RoutineConfig config) {
  if (!config.bufferRetinol) return day;
  final bufferedPm = applyRetinolBufferToSteps(day.pm, config);
  if (identical(bufferedPm, day.pm)) return day;
  return DayRoutine(
    am: day.am,
    pm: bufferedPm,
    pmLabel: day.pmLabel,
  );
}

/// Applies optional retinol buffering to every day in [plan].
/// Returns [plan] unchanged when [config.bufferRetinol] is `false`.
RoutinePlan applyRetinolBuffer(RoutinePlan plan, RoutineConfig config) {
  if (!config.bufferRetinol) return plan;
  return RoutinePlan(
    days: Map<int, DayRoutine>.unmodifiable({
      for (final entry in plan.days.entries)
        entry.key: applyRetinolBufferToDay(entry.value, config),
    }),
    warnings: plan.warnings,
  );
}

/// Single entry point wrapping [RoutineEngine.generate] and
/// [RoutineEngine.buildPmSteps] so every consumer sees the exact same
/// post-processed step order (including optional retinol buffering) without
/// modifying [RoutineEngine] internals.
class RoutinePlanner {
  const RoutinePlanner._();

  static RoutinePlan generate(
    List<SkinCareProduct> products, {
    DateTime? today,
    RoutineConfig config = const RoutineConfig(),
  }) {
    final plan = RoutineEngine.generate(
      products,
      today: today,
      config: config,
    );
    return applyRetinolBuffer(plan, config);
  }

  static List<RoutineStep> buildPmSteps({
    required List<SkinCareProduct> pmBaseProducts,
    required List<SkinCareProduct> masks,
    required SkinCareProduct? strongActiveProduct,
    RoutineConfig config = const RoutineConfig(),
  }) {
    final steps = RoutineEngine.buildPmSteps(
      pmBaseProducts: pmBaseProducts,
      masks: masks,
      strongActiveProduct: strongActiveProduct,
    );
    return applyRetinolBufferToSteps(steps, config);
  }
}
