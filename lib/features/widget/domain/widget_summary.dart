import 'dart:convert';

import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Active routine window displayed by the home screen widget.
enum WidgetSlot {
  morning,
  night;

  String get displayName => this == WidgetSlot.morning ? 'Morning' : 'Night';

  static WidgetSlot? fromKey(String? raw) {
    if (raw == 'morning') return WidgetSlot.morning;
    if (raw == 'night') return WidgetSlot.night;
    return null;
  }
}

/// Pure-Dart presentation model for one slot (AM or PM) of the widget.
class WidgetSlotSummary {
  final WidgetSlot slot;
  final String slotName;
  final int stepCount;
  final List<String> stepNames;
  final bool isDone;
  final bool isBlocked;
  final bool isSkipped;
  final int streak;
  final String streakText;
  final String? emptyMessage;
  final String? nightLabel;

  WidgetSlotSummary({
    required this.slot,
    required this.slotName,
    required this.stepCount,
    required List<String> stepNames,
    required this.isDone,
    required this.isBlocked,
    this.isSkipped = false,
    required this.streak,
    required this.streakText,
    this.emptyMessage,
    this.nightLabel,
  }) : stepNames = List<String>.unmodifiable(stepNames);

  String get stepCountText => '$stepCount ${stepCount == 1 ? 'step' : 'steps'}';

  Map<String, dynamic> toJson() {
    return {
      'slot': slot.name,
      'slotName': slotName,
      'stepCount': stepCount,
      'stepCountText': stepCountText,
      'stepNames': stepNames,
      'isDone': isDone,
      'isBlocked': isBlocked,
      'isSkipped': isSkipped,
      'streak': streak,
      'streakText': streakText,
      if (emptyMessage != null) 'emptyMessage': emptyMessage,
      if (nightLabel != null) 'nightLabel': nightLabel,
    };
  }

  factory WidgetSlotSummary.fromJson(Map<String, dynamic> json) {
    final slot = WidgetSlot.fromKey(json['slot'] as String?) ??
        WidgetSlot.morning;
    final rawSteps = json['stepNames'];
    final stepNames = rawSteps is List
        ? rawSteps.whereType<String>().toList()
        : const <String>[];
    final streak = json['streak'] is int ? json['streak'] as int : 0;
    return WidgetSlotSummary(
      slot: slot,
      slotName: (json['slotName'] as String?) ?? slot.displayName,
      stepCount: json['stepCount'] is int ? json['stepCount'] as int : 0,
      stepNames: stepNames,
      isDone: json['isDone'] == true,
      isBlocked: json['isBlocked'] == true,
      isSkipped: json['isSkipped'] == true,
      streak: streak,
      streakText: (json['streakText'] as String?) ??
          WidgetSummaryBuilder.formatStreakText(streak),
      emptyMessage: json['emptyMessage'] as String?,
      nightLabel: json['nightLabel'] as String?,
    );
  }
}

/// Daily snapshot written to Android SharedPreferences so the native widget
/// can render both AM and PM slots and switch cleanly at 15:00 local time.
class WidgetDaySnapshot {
  final String dateKey;
  final String themeMode;
  final int streak;
  final String streakText;
  final String expiringSoonText;
  final WidgetSlotSummary am;
  final WidgetSlotSummary pm;

  const WidgetDaySnapshot({
    required this.dateKey,
    required this.themeMode,
    required this.streak,
    required this.streakText,
    this.expiringSoonText = WidgetSummaryBuilder.noExpiringSoonMessage,
    required this.am,
    required this.pm,
  });

  WidgetSlotSummary summaryForTime(DateTime now) {
    return WidgetSummaryBuilder.slotForTime(now) == WidgetSlot.morning
        ? am
        : pm;
  }

  Map<String, dynamic> toJson() {
    return {
      'dateKey': dateKey,
      'themeMode': themeMode,
      'streak': streak,
      'streakText': streakText,
      'expiringSoonText': expiringSoonText,
      'am': am.toJson(),
      'pm': pm.toJson(),
    };
  }

  String toJsonString() => jsonEncode(toJson());

  factory WidgetDaySnapshot.fromJson(Map<String, dynamic> json) {
    final streak = json['streak'] is int ? json['streak'] as int : 0;
    return WidgetDaySnapshot(
      dateKey: (json['dateKey'] as String?) ?? '',
      themeMode: (json['themeMode'] as String?) ?? 'system',
      streak: streak,
      streakText: (json['streakText'] as String?) ??
          WidgetSummaryBuilder.formatStreakText(streak),
      expiringSoonText: (json['expiringSoonText'] as String?) ??
          WidgetSummaryBuilder.noExpiringSoonMessage,
      am: WidgetSlotSummary.fromJson(
        Map<String, dynamic>.from(json['am'] as Map),
      ),
      pm: WidgetSlotSummary.fromJson(
        Map<String, dynamic>.from(json['pm'] as Map),
      ),
    );
  }
}

/// Pure-Dart logic for home screen widget slot selection, summaries, and
/// one-tap slot completion.
class WidgetSummaryBuilder {
  const WidgetSummaryBuilder._();

  /// Local hour (24h) when the widget switches from Morning (AM) to Night (PM).
  static const int nightCutoffHour = 15;
  static const int maxPreviewSteps = 3;
  static const String blockedMessage = 'Add products in the app';
  static const String noExpiringSoonMessage = 'No products expiring soon';

  /// Before 15:00 local time -> Morning (AM); from 15:00 onward -> Night (PM).
  static WidgetSlot slotForTime(DateTime now) {
    return now.hour < nightCutoffHour ? WidgetSlot.morning : WidgetSlot.night;
  }

  static String formatStreakText(int streak) {
    return 'Streak: $streak ${streak == 1 ? 'day' : 'days'}';
  }

  /// Compact summary of non-finished products expiring within [windowDays]
  /// days for the Android expiring-soon home screen widget (`AMPM-066`).
  static String formatExpiringSoonText(
    List<SkinCareProduct> products,
    DateTime now, {
    int windowDays = 30,
  }) {
    final todayUtc = DateTime.utc(now.year, now.month, now.day);
    final upcoming = <({String name, int daysLeft})>[];
    for (final p in products) {
      if (p.status == ProductStatus.finished) continue;
      final expiry = p.effectiveExpiryDate;
      if (expiry == null) continue;
      final expUtc = DateTime.utc(expiry.year, expiry.month, expiry.day);
      final daysLeft = expUtc.difference(todayUtc).inDays;
      if (daysLeft >= 0 && daysLeft <= windowDays) {
        upcoming.add((name: p.name, daysLeft: daysLeft));
      }
    }
    if (upcoming.isEmpty) return noExpiringSoonMessage;
    upcoming.sort((a, b) {
      final byDays = a.daysLeft.compareTo(b.daysLeft);
      return byDays != 0 ? byDays : a.name.compareTo(b.name);
    });
    final shown = upcoming.take(2).map((item) {
      final when = item.daysLeft == 0 ? 'today' : 'in ${item.daysLeft}d';
      return '${item.name} ($when)';
    }).join(', ');
    final extra = upcoming.length - 2;
    return extra > 0 ? '$shown +$extra more' : shown;
  }

  /// Builds the summary for the active (or overridden) slot on [now]'s date.
  static WidgetSlotSummary buildSlotSummary({
    required RoutinePlan plan,
    required Map<String, DailyLogRecord> logs,
    required DateTime now,
    Set<String> pausedDates = const {},
    WidgetSlot? slotOverride,
    DayRoutine? effectiveDayRoutine,
    bool isSkipped = false,
  }) {
    final slot = slotOverride ?? slotForTime(now);
    final doneDates = {
      for (final entry in logs.entries)
        if (entry.value.done) entry.key,
    };
    final streak = StreakCalculator.current(
      doneDates,
      now,
      skippedDates: pausedDates,
    );
    final streakText = formatStreakText(streak);

    if (isSkipped) {
      return WidgetSlotSummary(
        slot: slot,
        slotName: slot.displayName,
        stepCount: 0,
        stepNames: const [],
        isDone: false,
        isBlocked: false,
        isSkipped: true,
        streak: streak,
        streakText: streakText,
      );
    }

    final dayRoutine = effectiveDayRoutine ?? plan.days[now.weekday];
    if (dayRoutine == null) {
      return WidgetSlotSummary(
        slot: slot,
        slotName: slot.displayName,
        stepCount: 0,
        stepNames: const [],
        isDone: false,
        isBlocked: true,
        streak: streak,
        streakText: streakText,
        emptyMessage: blockedMessage,
      );
    }

    final steps = slot == WidgetSlot.morning ? dayRoutine.am : dayRoutine.pm;
    if ((dayRoutine.am.isEmpty && dayRoutine.pm.isEmpty) || steps.isEmpty) {
      return WidgetSlotSummary(
        slot: slot,
        slotName: slot.displayName,
        stepCount: 0,
        stepNames: const [],
        isDone: false,
        isBlocked: true,
        streak: streak,
        streakText: streakText,
        emptyMessage: blockedMessage,
      );
    }

    final todayKey = StreakCalculator.dateKey(now);
    final record = logs[todayKey] ?? const DailyLogRecord();
    final checkedIds =
        slot == WidgetSlot.morning ? record.amCheckedIds : record.pmCheckedIds;
    final isSlotDone = steps.every((step) => checkedIds.contains(step.product.id));
    final stepNames = steps
        .take(maxPreviewSteps)
        .map((step) => step.product.name)
        .toList();

    return WidgetSlotSummary(
      slot: slot,
      slotName: slot.displayName,
      stepCount: steps.length,
      stepNames: stepNames,
      isDone: isSlotDone,
      isBlocked: false,
      streak: streak,
      streakText: streakText,
      nightLabel: slot == WidgetSlot.night && dayRoutine.pmLabel.isNotEmpty
          ? dayRoutine.pmLabel
          : null,
    );
  }

  /// Builds a full-day snapshot containing both AM and PM summaries for today.
  static WidgetDaySnapshot buildDaySnapshot({
    required RoutinePlan plan,
    required Map<String, DailyLogRecord> logs,
    required DateTime now,
    Set<String> pausedDates = const {},
    String themeMode = 'system',
    DayRoutine? effectiveDayRoutine,
    bool morningSkipped = false,
    bool nightSkipped = false,
    List<SkinCareProduct> products = const [],
  }) {
    final am = buildSlotSummary(
      plan: plan,
      logs: logs,
      now: now,
      pausedDates: pausedDates,
      slotOverride: WidgetSlot.morning,
      effectiveDayRoutine: effectiveDayRoutine,
      isSkipped: morningSkipped,
    );
    final pm = buildSlotSummary(
      plan: plan,
      logs: logs,
      now: now,
      pausedDates: pausedDates,
      slotOverride: WidgetSlot.night,
      effectiveDayRoutine: effectiveDayRoutine,
      isSkipped: nightSkipped,
    );
    return WidgetDaySnapshot(
      dateKey: StreakCalculator.dateKey(now),
      themeMode: themeMode,
      streak: am.streak,
      streakText: am.streakText,
      expiringSoonText: formatExpiringSoonText(products, now),
      am: am,
      pm: pm,
    );
  }

  /// Returns an updated daily log map with every planned step in [slot]
  /// marked checked for [date]. Leaves [logs] unchanged if [slot] has no steps.
  static Map<String, DailyLogRecord> markSlotDone({
    required Map<String, DailyLogRecord> logs,
    required DateTime date,
    required WidgetSlot slot,
    required DayRoutine dayRoutine,
  }) {
    final amPlanIds = dayRoutine.am.map((step) => step.product.id).toSet();
    final pmPlanIds = dayRoutine.pm.map((step) => step.product.id).toSet();
    final targetIds = slot == WidgetSlot.morning ? amPlanIds : pmPlanIds;
    if (targetIds.isEmpty) {
      return logs;
    }

    final dateKey = StreakCalculator.dateKey(date);
    final current = logs[dateKey] ?? const DailyLogRecord();

    final nextAm = current.amCheckedIds.intersection(amPlanIds);
    final nextPm = current.pmCheckedIds.intersection(pmPlanIds);
    if (slot == WidgetSlot.morning) {
      nextAm.addAll(amPlanIds);
    } else {
      nextPm.addAll(pmPlanIds);
    }

    final done = DailyLogRecord.computeDone(
      amPlanIds: amPlanIds,
      pmPlanIds: pmPlanIds,
      amCheckedIds: nextAm,
      pmCheckedIds: nextPm,
    );

    final updated = Map<String, DailyLogRecord>.from(logs);
    updated[dateKey] = DailyLogRecord(
      amCheckedIds: Set<int>.unmodifiable(nextAm),
      pmCheckedIds: Set<int>.unmodifiable(nextPm),
      done: done,
      skipReason: current.skipReason,
      skinCheckIn: current.skinCheckIn,
    );
    return Map<String, DailyLogRecord>.unmodifiable(updated);
  }
}
