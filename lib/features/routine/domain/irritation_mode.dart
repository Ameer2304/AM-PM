import 'dart:convert';

import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

/// User-selected skin irritation severity when starting Irritation Mode.
enum IrritationSeverity {
  mild('mild', 'Mild', 3),
  moderate('moderate', 'Moderate', 7),
  strong('strong', 'Strong', 14);

  final String wireValue;
  final String label;
  final int suggestedDays;

  const IrritationSeverity(this.wireValue, this.label, this.suggestedDays);

  static IrritationSeverity? tryFromWireValue(dynamic raw) {
    if (raw is! String) return null;
    for (final value in IrritationSeverity.values) {
      if (value.wireValue == raw) return value;
    }
    return null;
  }
}

/// Phase of an [IrritationMode] on a given local calendar date.
enum IrritationPhase {
  inactive,
  active,
  gentleRestart,
}

/// Persisted Irritation Mode window (`am_pm_irritation_mode` and optional
/// backup `data.irritationMode`).
class IrritationMode {
  static const List<int> durationChoices = [3, 5, 7, 10, 14];
  static const int minDurationDays = 1;
  static const int maxDurationDays = 30;
  static const int gentleRestartDays = 7;

  static const String neutralDisclaimer =
      'Pausing strong actives is a common approach. This is an app convention, '
      'not medical advice; if irritation is severe or does not improve, '
      'consider asking a professional.';

  final DateTime startDate;
  final DateTime endDate;
  final IrritationSeverity severity;
  final bool gentleRestart;
  final bool endedEarly;

  IrritationMode({
    required DateTime startDate,
    required DateTime endDate,
    required this.severity,
    this.gentleRestart = true,
    this.endedEarly = false,
  })  : startDate = calendarDate(startDate),
        endDate = calendarDate(endDate);

  static DateTime calendarDate(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day);

  static int _daysBetween(DateTime from, DateTime to) {
    final a = DateTime.utc(from.year, from.month, from.day);
    final b = DateTime.utc(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }

  /// Inclusive number of active recovery days (`1..30`).
  int get durationDays => _daysBetween(startDate, endDate) + 1;

  /// First calendar day of the 7-day gentle restart window.
  DateTime get restartStartDate =>
      DateTime(endDate.year, endDate.month, endDate.day + 1);

  /// Last inclusive calendar day of the 7-day gentle restart window.
  DateTime get restartEndDate =>
      DateTime(endDate.year, endDate.month, endDate.day + gentleRestartDays);

  /// Last inclusive calendar day this mode affects (including gentle restart
  /// when [gentleRestart] is enabled).
  DateTime get effectiveEndDate =>
      gentleRestart ? restartEndDate : endDate;

  IrritationMode copyWith({
    DateTime? startDate,
    DateTime? endDate,
    IrritationSeverity? severity,
    bool? gentleRestart,
    bool? endedEarly,
  }) {
    return IrritationMode(
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      severity: severity ?? this.severity,
      gentleRestart: gentleRestart ?? this.gentleRestart,
      endedEarly: endedEarly ?? this.endedEarly,
    );
  }

  /// Builds an [IrritationMode] starting on [today] for [days] inclusive days.
  factory IrritationMode.start({
    required DateTime today,
    required IrritationSeverity severity,
    required int days,
    bool gentleRestart = true,
  }) {
    final clampedDays = days.clamp(minDurationDays, maxDurationDays);
    final start = calendarDate(today);
    final end = DateTime(start.year, start.month, start.day + clampedDays - 1);
    return IrritationMode(
      startDate: start,
      endDate: end,
      severity: severity,
      gentleRestart: gentleRestart,
      endedEarly: false,
    );
  }

  IrritationPhase phaseOn(DateTime date) {
    if (endedEarly) return IrritationPhase.inactive;
    final day = calendarDate(date);
    if (!day.isBefore(startDate) && !day.isAfter(endDate)) {
      return IrritationPhase.active;
    }
    if (gentleRestart &&
        !day.isBefore(restartStartDate) &&
        !day.isAfter(restartEndDate)) {
      return IrritationPhase.gentleRestart;
    }
    return IrritationPhase.inactive;
  }

  bool isActiveOn(DateTime date) => phaseOn(date) == IrritationPhase.active;

  bool isInGentleRestartOn(DateTime date) =>
      phaseOn(date) == IrritationPhase.gentleRestart;

  bool isEffectiveOn(DateTime date) =>
      phaseOn(date) != IrritationPhase.inactive;

  /// Returns `true` when [date] is strictly past [effectiveEndDate] or the mode
  /// was ended early.
  bool isExpiredOn(DateTime date) {
    if (endedEarly) return true;
    final day = calendarDate(date);
    return day.isAfter(effectiveEndDate);
  }

  /// 1-based day index (`1..durationDays`) during the active window, or `null`
  /// outside it.
  int? dayNumberOn(DateTime date) {
    if (!isActiveOn(date)) return null;
    return _daysBetween(startDate, calendarDate(date)) + 1;
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'startDate': StreakCalculator.dateKey(startDate),
      'endDate': StreakCalculator.dateKey(endDate),
      'severity': severity.wireValue,
      'gentleRestart': gentleRestart,
      if (endedEarly) 'endedEarly': true,
    };
  }

  static const Set<String> _allowedJsonKeys = {
    'startDate',
    'endDate',
    'severity',
    'gentleRestart',
    'endedEarly',
  };

  /// Strictly validates and decodes a JSON map. Returns `null` on any invalid
  /// field, unknown key, out-of-order dates, or length outside `1..30` days.
  static IrritationMode? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    for (final key in raw.keys) {
      if (key is! String || !_allowedJsonKeys.contains(key)) {
        return null;
      }
    }

    final rawStart = raw['startDate'];
    final rawEnd = raw['endDate'];
    if (rawStart is! String || rawEnd is! String) return null;

    final start = StreakCalculator.parseDateKey(rawStart);
    final end = StreakCalculator.parseDateKey(rawEnd);
    if (start == null || end == null || end.isBefore(start)) return null;

    final length = _daysBetween(start, end) + 1;
    if (length < minDurationDays || length > maxDurationDays) return null;

    final severity = IrritationSeverity.tryFromWireValue(raw['severity']);
    if (severity == null) return null;

    final gentleRestart = raw['gentleRestart'];
    if (gentleRestart is! bool) return null;

    final rawEndedEarly = raw['endedEarly'];
    if (rawEndedEarly != null && rawEndedEarly is! bool) return null;

    return IrritationMode(
      startDate: start,
      endDate: end,
      severity: severity,
      gentleRestart: gentleRestart,
      endedEarly: rawEndedEarly == true,
    );
  }

  static IrritationMode? tryFromStorageJsonString(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return tryFromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is IrritationMode &&
        other.startDate == startDate &&
        other.endDate == endDate &&
        other.severity == severity &&
        other.gentleRestart == gentleRestart &&
        other.endedEarly == endedEarly;
  }

  @override
  int get hashCode => Object.hash(
        startDate,
        endDate,
        severity,
        gentleRestart,
        endedEarly,
      );

  @override
  String toString() =>
      'IrritationMode(${StreakCalculator.dateKey(startDate)}..${StreakCalculator.dateKey(endDate)}, '
      '${severity.wireValue}, gentleRestart: $gentleRestart, endedEarly: $endedEarly)';
}

/// Summary of one weekday/date during a 7-day gentle restart window.
class GentleRestartDayInfo {
  final DateTime date;
  final String plannedLabel;
  final String effectiveLabel;
  final bool isCapped;

  const GentleRestartDayInfo({
    required this.date,
    required this.plannedLabel,
    required this.effectiveLabel,
    required this.isCapped,
  });
}

/// Pure-Dart filter that derives effective daily routines during an
/// [IrritationMode] and its optional 7-day gentle restart window without mutating
/// [RoutineEngine], [RoutineConfig], or [RoutinePlan].
class IrritationModeResolver {
  const IrritationModeResolver._();

  static const String recoveryNightLabel = 'Recovery night';

  /// Returns `true` when [step] contains Retinol or AHA.
  static bool isStrongActiveStep(RoutineStep step) {
    return step.product.actives.contains(ActiveIngredient.retinol) ||
        step.product.actives.contains(ActiveIngredient.aha);
  }

  /// Returns `true` when the shelf has at least one non-expired non-sunscreen
  /// Retinol or AHA product that irritation mode can pause.
  static bool hasStrongActiveProducts(
    List<SkinCareProduct> products, {
    required DateTime date,
  }) {
    final todayDate = IrritationMode.calendarDate(date);
    for (final product in products) {
      final expiry = product.expiryDate;
      if (expiry != null) {
        final expiryDay = IrritationMode.calendarDate(expiry);
        if (expiryDay.isBefore(todayDate)) continue;
      }
      if (product.type == ProductType.sunscreen) continue;
      if (product.actives.contains(ActiveIngredient.retinol) ||
          product.actives.contains(ActiveIngredient.aha)) {
        return true;
      }
    }
    return false;
  }

  /// Computes the gentle-restart schedule across `mode.restartStartDate..mode.restartEndDate`.
  ///
  /// Keeps the **first** planned Retinol night and **first** planned AHA night in
  /// chronological order; all subsequent Retinol or AHA nights in that 7-day
  /// window are capped to `'Rest night'` (without moving any weekday).
  static List<GentleRestartDayInfo> analyzeRestartWindow({
    required RoutinePlan plan,
    required IrritationMode mode,
  }) {
    if (!mode.gentleRestart || mode.endedEarly) {
      return const <GentleRestartDayInfo>[];
    }

    var retinolCount = 0;
    var ahaCount = 0;
    final start = mode.restartStartDate;
    final result = <GentleRestartDayInfo>[];

    for (var i = 0; i < IrritationMode.gentleRestartDays; i++) {
      final date = DateTime(start.year, start.month, start.day + i);
      final planned = plan.forDate(date);
      final isRetinolNight = planned.pmLabel == 'Retinol night';
      final isAhaNight = planned.pmLabel == 'AHA night';
      var isCapped = false;

      if (isRetinolNight) {
        if (retinolCount >= 1) {
          isCapped = true;
        }
        retinolCount++;
      } else if (isAhaNight) {
        if (ahaCount >= 1) {
          isCapped = true;
        }
        ahaCount++;
      }

      result.add(
        GentleRestartDayInfo(
          date: date,
          plannedLabel: planned.pmLabel,
          effectiveLabel: isCapped ? 'Rest night' : planned.pmLabel,
          isCapped: isCapped,
        ),
      );
    }

    return List<GentleRestartDayInfo>.unmodifiable(result);
  }

  /// Applies [mode] to [planned] for calendar [date] while preserving the
  /// engine's exact step layering order.
  static DayRoutine applyToDay({
    required DayRoutine planned,
    required RoutinePlan plan,
    required DateTime date,
    required IrritationMode? mode,
  }) {
    if (mode == null) return planned;
    final phase = mode.phaseOn(date);
    if (phase == IrritationPhase.inactive) return planned;

    if (phase == IrritationPhase.active) {
      // AM keeps sunscreen (even if strong actives were ticked on it) and
      // drops any non-sunscreen strong actives; PM drops all strong actives.
      final filteredAm = List<RoutineStep>.unmodifiable(
        planned.am.where(
          (step) =>
              step.type == ProductType.sunscreen || !isStrongActiveStep(step),
        ),
      );
      final filteredPm = unbufferPmSteps(
        List<RoutineStep>.unmodifiable(
          planned.pm.where((step) => !isStrongActiveStep(step)),
        ),
      );
      return DayRoutine(
        am: filteredAm,
        pm: filteredPm,
        pmLabel: recoveryNightLabel,
      );
    }

    // Gentle restart window: cap Retinol nights and AHA nights to 1 each.
    final day = IrritationMode.calendarDate(date);
    final window = analyzeRestartWindow(plan: plan, mode: mode);
    GentleRestartDayInfo? match;
    for (final item in window) {
      if (item.date == day) {
        match = item;
        break;
      }
    }
    if (match == null || !match.isCapped) return planned;

    final filteredPm = unbufferPmSteps(
      List<RoutineStep>.unmodifiable(
        planned.pm.where((step) => !isStrongActiveStep(step)),
      ),
    );
    return DayRoutine(
      am: planned.am,
      pm: filteredPm,
      pmLabel: 'Rest night',
    );
  }

  /// Canonical effective-routine pipeline: applies [mode] first and any
  /// single-day [dayOverride] second. Strong-night swaps (`swap_retinol`,
  /// `swap_aha`) are suppressed whenever [mode] is active on [date].
  static DayRoutine resolveEffectiveDay({
    required RoutinePlan plan,
    required List<SkinCareProduct> products,
    required DateTime date,
    required IrritationMode? mode,
    required DaySlotOverrides? dayOverride,
    RoutineConfig config = const RoutineConfig(),
  }) {
    final planned = plan.forDate(date);
    final modeFiltered = applyToDay(
      planned: planned,
      plan: plan,
      date: date,
      mode: mode,
    );
    final sanitizeStrongSwap =
        mode != null && mode.isActiveOn(date) && dayOverride?.night?.isStrongSwap == true;
    final effectiveOverride = sanitizeStrongSwap
        ? dayOverride!.withSlot(WidgetSlot.night, null)
        : dayOverride;
    return DayOverrideResolver.apply(
      planned: modeFiltered,
      products: products,
      date: date,
      override: effectiveOverride,
      config: config,
    );
  }
}
