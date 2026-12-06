import 'dart:convert';

import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

/// Entries older than this many days are pruned from storage on load.
const int dayOverrideRetentionDays = 60;

/// Night types selectable when swapping tonight's routine.
enum NightSwapType {
  rest('Rest night', SlotOverride.swapRest),
  retinol('Retinol night', SlotOverride.swapRetinol),
  aha('AHA night', SlotOverride.swapAha),
  mask('Mask night', SlotOverride.swapMask);

  final String pmLabel;
  final SlotOverride override;

  const NightSwapType(this.pmLabel, this.override);

  static NightSwapType? fromPmLabel(String label) {
    for (final type in NightSwapType.values) {
      if (type.pmLabel == label) return type;
    }
    return null;
  }
}

/// Single-day override applied to one slot (Morning or Night) without changing
/// the weekly [RoutinePlan] or [RoutineConfig].
enum SlotOverride {
  skipActive('skip_active'),
  skipSlot('skip_slot'),
  swapRest('swap_rest'),
  swapRetinol('swap_retinol'),
  swapAha('swap_aha'),
  swapMask('swap_mask');

  final String wireValue;

  const SlotOverride(this.wireValue);

  bool get isSwap =>
      this == swapRest ||
      this == swapRetinol ||
      this == swapAha ||
      this == swapMask;

  bool get isStrongSwap => this == swapRetinol || this == swapAha;

  bool get isAllowedForMorning => this == skipActive || this == skipSlot;

  NightSwapType? get swapType {
    switch (this) {
      case swapRest:
        return NightSwapType.rest;
      case swapRetinol:
        return NightSwapType.retinol;
      case swapAha:
        return NightSwapType.aha;
      case swapMask:
        return NightSwapType.mask;
      case skipActive:
      case skipSlot:
        return null;
    }
  }

  String get bannerText {
    switch (this) {
      case skipActive:
        return 'Active skipped for today';
      case skipSlot:
        return 'Skipped for today';
      case swapRest:
        return 'Swapped to Rest night';
      case swapRetinol:
        return 'Swapped to Retinol night';
      case swapAha:
        return 'Swapped to AHA night';
      case swapMask:
        return 'Swapped to Mask night';
    }
  }

  static SlotOverride? tryFromWireValue(dynamic raw) {
    if (raw is! String) return null;
    for (final value in SlotOverride.values) {
      if (value.wireValue == raw) return value;
    }
    return null;
  }
}

/// Morning and/or Night overrides stored for a single calendar date.
class DaySlotOverrides {
  final SlotOverride? morning;
  final SlotOverride? night;

  const DaySlotOverrides({
    this.morning,
    this.night,
  });

  bool get isEmpty => morning == null && night == null;
  bool get isMorningSkipped => morning == SlotOverride.skipSlot;
  bool get isNightSkipped => night == SlotOverride.skipSlot;
  bool get isFullySkipped => isMorningSkipped && isNightSkipped;

  SlotOverride? forSlot(WidgetSlot slot) =>
      slot == WidgetSlot.morning ? morning : night;

  bool isSlotSkipped(WidgetSlot slot) => forSlot(slot) == SlotOverride.skipSlot;

  DaySlotOverrides withSlot(WidgetSlot slot, SlotOverride? override) {
    return slot == WidgetSlot.morning
        ? DaySlotOverrides(morning: override, night: night)
        : DaySlotOverrides(morning: morning, night: override);
  }

  Map<String, dynamic> toJson() {
    return {
      if (morning != null) 'morning': morning!.wireValue,
      if (night != null) 'night': night!.wireValue,
    };
  }

  /// Strictly parses `{morning?: ..., night?: ...}`. Returns `null` if the
  /// object is empty, contains unknown keys, has invalid override strings, or
  /// attempts to assign a swap override to `morning`.
  static DaySlotOverrides? tryFromJson(dynamic raw) {
    if (raw is! Map || raw.isEmpty) return null;
    SlotOverride? morning;
    SlotOverride? night;

    for (final entry in raw.entries) {
      final key = entry.key;
      if (key == 'morning') {
        final parsed = SlotOverride.tryFromWireValue(entry.value);
        if (parsed == null || !parsed.isAllowedForMorning) return null;
        morning = parsed;
      } else if (key == 'night') {
        final parsed = SlotOverride.tryFromWireValue(entry.value);
        if (parsed == null) return null;
        night = parsed;
      } else {
        return null;
      }
    }

    final result = DaySlotOverrides(morning: morning, night: night);
    return result.isEmpty ? null : result;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DaySlotOverrides &&
        other.morning == morning &&
        other.night == night;
  }

  @override
  int get hashCode => Object.hash(morning, night);

  @override
  String toString() =>
      'DaySlotOverrides(morning: $morning, night: $night)';
}

/// Pure-Dart JSON codec, date-key pruning, and excused-date extraction for
/// persisted day overrides (`am_pm_day_overrides` and backup `dayOverrides`).
class DayOverrideCodec {
  const DayOverrideCodec._();

  static Map<String, dynamic> toJsonMap(
    Map<String, DaySlotOverrides> overrides,
  ) {
    final sortedKeys = overrides.keys.toList()..sort();
    return <String, dynamic>{
      for (final key in sortedKeys)
        if (!overrides[key]!.isEmpty) key: overrides[key]!.toJson(),
    };
  }

  /// Strictly validates and parses a `dateKey -> {morning?, night?}` map.
  /// Returns `null` if any key or value is invalid.
  static Map<String, DaySlotOverrides>? tryFromJsonMap(dynamic raw) {
    if (raw is! Map) return null;
    final result = <String, DaySlotOverrides>{};
    for (final entry in raw.entries) {
      final key = entry.key;
      if (key is! String || StreakCalculator.parseDateKey(key) == null) {
        return null;
      }
      final parsed = DaySlotOverrides.tryFromJson(entry.value);
      if (parsed == null) return null;
      result[key] = parsed;
    }
    return Map<String, DaySlotOverrides>.unmodifiable(result);
  }

  /// Parses a stored Hive JSON string, returning `null` if corrupt or invalid.
  static Map<String, DaySlotOverrides>? tryFromStorageJsonString(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return tryFromJsonMap(decoded);
    } catch (_) {
      return null;
    }
  }

  /// Drops entries whose calendar date is strictly older than [retentionDays]
  /// days before [today]'s calendar date.
  static Map<String, DaySlotOverrides> pruneOldEntries(
    Map<String, DaySlotOverrides> overrides, {
    required DateTime today,
    int retentionDays = dayOverrideRetentionDays,
  }) {
    final todayDate = DateTime(today.year, today.month, today.day);
    final cutoff = DateTime(
      todayDate.year,
      todayDate.month,
      todayDate.day - retentionDays,
    );
    final kept = <String, DaySlotOverrides>{};
    for (final entry in overrides.entries) {
      if (entry.value.isEmpty) continue;
      final parsed = StreakCalculator.parseDateKey(entry.key);
      if (parsed == null || parsed.isBefore(cutoff)) continue;
      kept[entry.key] = entry.value;
    }
    return Map<String, DaySlotOverrides>.unmodifiable(kept);
  }

  /// Returns all date keys where both Morning and Night were skipped by the
  /// user, matching [StreakCalculator]'s neutral excused-day semantics.
  static Set<String> fullySkippedDates(
    Map<String, DaySlotOverrides> overrides,
  ) {
    return {
      for (final entry in overrides.entries)
        if (entry.value.isFullySkipped) entry.key,
    };
  }

  /// Returns all date keys where at least one slot (Morning or Night) was
  /// skipped by the user.
  static Set<String> anySkippedDates(
    Map<String, DaySlotOverrides> overrides,
  ) {
    return {
      for (final entry in overrides.entries)
        if (entry.value.isMorningSkipped || entry.value.isNightSkipped)
          entry.key,
    };
  }
}

/// Pure-Dart resolver that applies a single-day [DaySlotOverrides] to a
/// planned [DayRoutine] without mutating the weekly [RoutinePlan].
class DayOverrideResolver {
  const DayOverrideResolver._();

  /// Returns `true` when [step] contains a strong active (retinol/AHA) or is a
  /// mask, making it removable by [SlotOverride.skipActive].
  static bool isRemovableActiveOrMask(RoutineStep step) {
    return step.product.actives.contains(ActiveIngredient.retinol) ||
        step.product.actives.contains(ActiveIngredient.aha) ||
        step.type == ProductType.mask;
  }

  /// Returns `true` when [steps] has at least one strong active or mask.
  static bool hasRemovableActiveOrMask(List<RoutineStep> steps) =>
      steps.any(isRemovableActiveOrMask);

  /// Returns the night swap types possible for [products] on [date] (never
  /// including expired products or actives absent from the shelf). When
  /// [allowStrongActives] is `false` (e.g. during active Irritation Mode),
  /// Retinol and AHA swaps are omitted.
  static List<NightSwapType> availableNightSwaps({
    required List<SkinCareProduct> products,
    required DateTime date,
    bool allowStrongActives = true,
  }) {
    final pools = _classifyPmPools(products: products, date: date);
    return List<NightSwapType>.unmodifiable([
      NightSwapType.rest,
      if (allowStrongActives && pools.retinol.isNotEmpty) NightSwapType.retinol,
      if (allowStrongActives && pools.aha.isNotEmpty) NightSwapType.aha,
      if (pools.masks.isNotEmpty) NightSwapType.mask,
    ]);
  }

  /// Returns the warnings from [plan] that apply to Tonight's swap sheet
  /// (excludes AM-only sunscreen warnings).
  static List<RoutineWarning> nightSwapWarnings(RoutinePlan plan) {
    return plan.warnings
        .where(
          (w) =>
              w.code != RoutineWarningCode.missingSunscreen &&
              w.code != RoutineWarningCode.multipleSunscreens,
        )
        .toList(growable: false);
  }

  /// Resolves the effective [DayRoutine] for [date] by looking up [date]'s
  /// entry in [allOverrides] (entries on other dates are ignored).
  static DayRoutine resolveForDate({
    required DayRoutine planned,
    required List<SkinCareProduct> products,
    required DateTime date,
    required Map<String, DaySlotOverrides> allOverrides,
    RoutineConfig config = const RoutineConfig(),
  }) {
    final override = allOverrides[StreakCalculator.dateKey(date)];
    return apply(
      planned: planned,
      products: products,
      date: date,
      override: override,
      config: config,
    );
  }

  /// Applies [override] to [planned] for [date] using [products] and
  /// [RoutinePlanner.buildPmSteps], keeping layering order and every rule
  /// intact (expired products excluded; retinol and AHA never share a night).
  static DayRoutine apply({
    required DayRoutine planned,
    required List<SkinCareProduct> products,
    required DateTime date,
    required DaySlotOverrides? override,
    RoutineConfig config = const RoutineConfig(),
  }) {
    if (override == null || override.isEmpty) return planned;

    final effectiveAm = _applyMorning(planned.am, override.morning);
    final (:steps, :pmLabel) = _applyNight(
      planned: planned,
      products: products,
      date: date,
      nightOverride: override.night,
      config: config,
    );

    return DayRoutine(
      am: effectiveAm,
      pm: steps,
      pmLabel: pmLabel,
    );
  }

  static List<RoutineStep> _applyMorning(
    List<RoutineStep> plannedAm,
    SlotOverride? morningOverride,
  ) {
    if (morningOverride == null) return plannedAm;
    switch (morningOverride) {
      case SlotOverride.skipSlot:
        return const [];
      case SlotOverride.skipActive:
        return List<RoutineStep>.unmodifiable(
          plannedAm.where((s) => !isRemovableActiveOrMask(s)),
        );
      case SlotOverride.swapRest:
      case SlotOverride.swapRetinol:
      case SlotOverride.swapAha:
      case SlotOverride.swapMask:
        // Morning has no swap; ignore defensively.
        return plannedAm;
    }
  }

  static ({List<RoutineStep> steps, String pmLabel}) _applyNight({
    required DayRoutine planned,
    required List<SkinCareProduct> products,
    required DateTime date,
    required SlotOverride? nightOverride,
    required RoutineConfig config,
  }) {
    if (nightOverride == null) {
      return (steps: planned.pm, pmLabel: planned.pmLabel);
    }

    switch (nightOverride) {
      case SlotOverride.skipSlot:
        return (steps: const [], pmLabel: 'Skipped');

      case SlotOverride.skipActive:
        final gentleSteps = unbufferPmSteps(
          List<RoutineStep>.unmodifiable(
            planned.pm.where((s) => !isRemovableActiveOrMask(s)),
          ),
        );
        return (steps: gentleSteps, pmLabel: 'Rest night');

      case SlotOverride.swapRest:
        final pools = _classifyPmPools(products: products, date: date);
        return (
          steps: RoutinePlanner.buildPmSteps(
            pmBaseProducts: pools.pmBase,
            masks: const [],
            strongActiveProduct: null,
            config: config,
          ),
          pmLabel: NightSwapType.rest.pmLabel,
        );

      case SlotOverride.swapRetinol:
        final pools = _classifyPmPools(products: products, date: date);
        if (pools.retinol.isEmpty) {
          // Shelf changed or product expired: fall back safely to Rest night.
          return (
            steps: RoutinePlanner.buildPmSteps(
              pmBaseProducts: pools.pmBase,
              masks: const [],
              strongActiveProduct: null,
              config: config,
            ),
            pmLabel: NightSwapType.rest.pmLabel,
          );
        }
        final chosen = _pickStrongProduct(
          pool: pools.retinol,
          plannedPm: planned.pm,
        );
        return (
          steps: RoutinePlanner.buildPmSteps(
            pmBaseProducts: pools.pmBase,
            masks: const [],
            strongActiveProduct: chosen,
            config: config,
          ),
          pmLabel: NightSwapType.retinol.pmLabel,
        );

      case SlotOverride.swapAha:
        final pools = _classifyPmPools(products: products, date: date);
        if (pools.aha.isEmpty) {
          return (
            steps: RoutinePlanner.buildPmSteps(
              pmBaseProducts: pools.pmBase,
              masks: const [],
              strongActiveProduct: null,
              config: config,
            ),
            pmLabel: NightSwapType.rest.pmLabel,
          );
        }
        final chosen = _pickStrongProduct(
          pool: pools.aha,
          plannedPm: planned.pm,
        );
        return (
          steps: RoutinePlanner.buildPmSteps(
            pmBaseProducts: pools.pmBase,
            masks: const [],
            strongActiveProduct: chosen,
            config: config,
          ),
          pmLabel: NightSwapType.aha.pmLabel,
        );

      case SlotOverride.swapMask:
        final pools = _classifyPmPools(products: products, date: date);
        if (pools.masks.isEmpty) {
          return (
            steps: RoutinePlanner.buildPmSteps(
              pmBaseProducts: pools.pmBase,
              masks: const [],
              strongActiveProduct: null,
              config: config,
            ),
            pmLabel: NightSwapType.rest.pmLabel,
          );
        }
        return (
          steps: RoutinePlanner.buildPmSteps(
            pmBaseProducts: pools.pmBase,
            masks: pools.masks,
            strongActiveProduct: null,
            config: config,
          ),
          pmLabel: NightSwapType.mask.pmLabel,
        );
    }
  }

  /// Keeps tonight's already-rotated product from [pool] if present, otherwise
  /// picks the lowest-ID valid product deterministically.
  static SkinCareProduct _pickStrongProduct({
    required List<SkinCareProduct> pool,
    required List<RoutineStep> plannedPm,
  }) {
    final poolIds = pool.map((p) => p.id).toSet();
    for (final step in plannedPm) {
      if (poolIds.contains(step.product.id)) {
        return pool.firstWhere((p) => p.id == step.product.id);
      }
    }
    return pool.first;
  }

  /// Mirrors [RoutineEngine.generate]'s product filtering and partitioning
  /// rules so swaps never include expired items, sunscreens, or retinol+AHA
  /// clashes.
  static ({
    List<SkinCareProduct> pmBase,
    List<SkinCareProduct> masks,
    List<SkinCareProduct> retinol,
    List<SkinCareProduct> aha,
  }) _classifyPmPools({
    required List<SkinCareProduct> products,
    required DateTime date,
  }) {
    final todayDate = DateTime(date.year, date.month, date.day);
    final sorted = List<SkinCareProduct>.from(products)
      ..sort((a, b) => a.id.compareTo(b.id));

    final pmBase = <SkinCareProduct>[];
    final masks = <SkinCareProduct>[];
    final retinol = <SkinCareProduct>[];
    final aha = <SkinCareProduct>[];

    for (final product in sorted) {
      final expiry = product.expiryDate;
      if (expiry != null) {
        final expiryDay = DateTime(expiry.year, expiry.month, expiry.day);
        if (expiryDay.isBefore(todayDate)) {
          continue;
        }
      }

      if (product.type == ProductType.sunscreen) {
        continue;
      }

      final hasRetinol = product.actives.contains(ActiveIngredient.retinol);
      final hasAha = product.actives.contains(ActiveIngredient.aha);
      if (hasRetinol || hasAha) {
        if (hasRetinol) {
          retinol.add(product);
        } else {
          aha.add(product);
        }
        continue;
      }

      if (product.type == ProductType.mask) {
        masks.add(product);
        continue;
      }

      if (product.useTime == UseTime.pm || product.useTime == UseTime.both) {
        pmBase.add(product);
      }
    }

    return (
      pmBase: pmBase,
      masks: masks,
      retinol: retinol,
      aha: aha,
    );
  }
}
