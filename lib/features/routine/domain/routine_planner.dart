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

/// Reorders [steps] according to optional `stepOrderLock` (`AMPM-052`) while
/// always keeping sunscreens last in AM.
List<RoutineStep> applyStepOrderLocks(
  List<RoutineStep> steps, {
  required bool isMorning,
}) {
  if (steps.length <= 1 ||
      !steps.any((s) => s.product.stepOrderLock != null)) {
    return steps;
  }

  final sunscreens = isMorning
      ? [for (final s in steps) if (s.type == ProductType.sunscreen) s]
      : const <RoutineStep>[];
  final movable = isMorning
      ? [for (final s in steps) if (s.type != ProductType.sunscreen) s]
      : List<RoutineStep>.from(steps);

  final locked = [
    for (final s in movable)
      if (s.product.stepOrderLock != null) s,
  ]..sort((a, b) {
      final byLock =
          a.product.stepOrderLock!.compareTo(b.product.stepOrderLock!);
      return byLock != 0 ? byLock : a.product.id.compareTo(b.product.id);
    });
  final unlocked = [
    for (final s in movable)
      if (s.product.stepOrderLock == null) s,
  ];

  final slots = List<RoutineStep?>.filled(movable.length, null);
  for (final step in locked) {
    var target = (step.product.stepOrderLock! - 1).clamp(0, slots.length - 1);
    while (slots[target] != null && target < slots.length - 1) {
      target++;
    }
    if (slots[target] != null) {
      target = slots.indexWhere((e) => e == null);
    }
    if (target >= 0) {
      slots[target] = step;
    }
  }

  var unlockedIdx = 0;
  for (var i = 0; i < slots.length; i++) {
    if (slots[i] == null) {
      slots[i] = unlocked[unlockedIdx++];
    }
  }

  return List<RoutineStep>.unmodifiable(<RoutineStep>[
    for (final s in slots)
      if (s != null) s,
    ...sunscreens,
  ]);
}

bool _isStrongActiveProduct(SkinCareProduct p) =>
    p.type != ProductType.sunscreen &&
    (p.actives.contains(ActiveIngredient.retinol) ||
        p.actives.contains(ActiveIngredient.aha));

/// Applies optional per-product `pinnedWeekdays` and `stepOrderLock`
/// (`AMPM-052`) while preserving `docs/ROUTINE_RULES.md` safety rules
/// (expired excluded, Sunscreen AM-only & last, Retinol and AHA never on the
/// same night).
RoutinePlan applyPinningAndOrderLocks(
  RoutinePlan plan,
  List<SkinCareProduct> products, {
  DateTime? today,
}) {
  final hasCustomization = products.any(
    (p) => p.pinnedWeekdays.isNotEmpty || p.stepOrderLock != null,
  );
  if (!hasCustomization) return plan;

  final now = today ?? DateTime.now();
  final todayDate = DateTime(now.year, now.month, now.day);
  final pinnedProducts = [
    for (final p in products)
      if (p.pinnedWeekdays.isNotEmpty &&
          (p.expiryDate == null ||
              !DateTime(p.expiryDate!.year, p.expiryDate!.month, p.expiryDate!.day)
                  .isBefore(todayDate)))
        p,
  ]..sort((a, b) => a.id.compareTo(b.id));

  final nextDays = <int, DayRoutine>{};

  for (final entry in plan.days.entries) {
    final weekday = entry.key;
    final day = entry.value;
    final am = List<RoutineStep>.from(day.am);
    final pm = List<RoutineStep>.from(day.pm);

    for (final product in pinnedProducts) {
      final shouldInclude = product.pinnedWeekdays.contains(weekday);
      if (!shouldInclude) {
        am.removeWhere((s) => s.product.id == product.id);
        pm.removeWhere((s) => s.product.id == product.id);
        continue;
      }

      // Include in allowed slot(s) while respecting safety rules.
      final isSunscreen = product.type == ProductType.sunscreen;
      final isStrong = _isStrongActiveProduct(product);
      final isMask = product.type == ProductType.mask && !isStrong;

      if (isSunscreen) {
        if (!am.any((s) => s.product.id == product.id)) {
          am.add(RoutineStep(product: product, type: product.type));
        }
      } else if (isStrong) {
        final isRetinol = product.actives.contains(ActiveIngredient.retinol);
        final pmHasAha = pm.any(
          (s) =>
              s.product.id != product.id &&
              s.type != ProductType.sunscreen &&
              s.product.actives.contains(ActiveIngredient.aha),
        );
        final pmHasRetinol = pm.any(
          (s) =>
              s.product.id != product.id &&
              s.type != ProductType.sunscreen &&
              s.product.actives.contains(ActiveIngredient.retinol),
        );
        final clashes = (isRetinol && pmHasAha) || (!isRetinol && pmHasRetinol);
        if (!clashes && !pm.any((s) => s.product.id == product.id)) {
          pm.add(RoutineStep(product: product, type: ProductType.treatment));
        }
      } else if (isMask) {
        final pmHasStrong = pm.any((s) => _isStrongActiveProduct(s.product));
        if (!pmHasStrong && !pm.any((s) => s.product.id == product.id)) {
          pm.add(RoutineStep(product: product, type: product.type));
        }
      } else {
        if (product.useTime != UseTime.pm &&
            !am.any((s) => s.product.id == product.id)) {
          am.add(RoutineStep(product: product, type: product.type));
        }
        if (product.useTime != UseTime.am &&
            !pm.any((s) => s.product.id == product.id)) {
          pm.add(RoutineStep(product: product, type: product.type));
        }
      }
    }

    // Recompute PM label accurately after pinning adjustments.
    final hasRetinolPm = pm.any(
      (s) =>
          s.type != ProductType.sunscreen &&
          s.product.actives.contains(ActiveIngredient.retinol),
    );
    final hasAhaPm = pm.any(
      (s) =>
          s.type != ProductType.sunscreen &&
          s.product.actives.contains(ActiveIngredient.aha),
    );
    final hasMaskPm = pm.any((s) => s.type == ProductType.mask);
    final pmLabel = hasRetinolPm
        ? 'Retinol night'
        : hasAhaPm
            ? 'AHA night'
            : hasMaskPm
                ? 'Mask night'
                : 'Rest night';

    nextDays[weekday] = DayRoutine(
      am: applyStepOrderLocks(am, isMorning: true),
      pm: applyStepOrderLocks(pm, isMorning: false),
      pmLabel: pmLabel,
    );
  }

  return RoutinePlan(
    days: Map<int, DayRoutine>.unmodifiable(nextDays),
    warnings: plan.warnings,
  );
}

/// Single entry point wrapping [RoutineEngine.generate] and
/// [RoutineEngine.buildPmSteps] so every consumer sees the exact same
/// post-processed step order (including optional retinol buffering, weekday
/// pinning, and step order locks) without modifying [RoutineEngine] internals.
class RoutinePlanner {
  const RoutinePlanner._();

  static RoutinePlan generate(
    List<SkinCareProduct> products, {
    DateTime? today,
    RoutineConfig config = const RoutineConfig(),
  }) {
    final faceProducts = [
      for (final p in products)
        if (p.zone == BodyZone.face) p,
    ];
    final plan = RoutineEngine.generate(
      faceProducts,
      today: today,
      config: config,
    );
    final customized =
        applyPinningAndOrderLocks(plan, faceProducts, today: today);
    return applyRetinolBuffer(customized, config);
  }

  static List<RoutineStep> buildPmSteps({
    required List<SkinCareProduct> pmBaseProducts,
    required List<SkinCareProduct> masks,
    required SkinCareProduct? strongActiveProduct,
    RoutineConfig config = const RoutineConfig(),
  }) {
    final faceBase = [
      for (final p in pmBaseProducts)
        if (p.zone == BodyZone.face) p,
    ];
    final faceMasks = [
      for (final p in masks)
        if (p.zone == BodyZone.face) p,
    ];
    final faceStrong = strongActiveProduct?.zone == BodyZone.face
        ? strongActiveProduct
        : null;
    final steps = RoutineEngine.buildPmSteps(
      pmBaseProducts: faceBase,
      masks: faceMasks,
      strongActiveProduct: faceStrong,
    );
    final ordered = applyStepOrderLocks(steps, isMorning: false);
    return applyRetinolBufferToSteps(ordered, config);
  }
}
