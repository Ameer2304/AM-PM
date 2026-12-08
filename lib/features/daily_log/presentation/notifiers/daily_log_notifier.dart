import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

const String dailyLogStorageKey = 'am_pm_daily_logs';

final dailyLogProvider =
    StateNotifierProvider<DailyLogNotifier, Map<String, DailyLogRecord>>((ref) {
  final sessionManager = ref.read(sessionManagerProvider);
  final notificationService = ref.read(notificationServiceProvider);
  return DailyLogNotifier(
    sessionManager,
    cancelNotification: notificationService.cancelNotificationById,
  );
});

class DailyLogNotifier extends StateNotifier<Map<String, DailyLogRecord>> {
  final SessionManager _sessionManager;
  final Future<void> Function(int id)? _cancelNotification;

  DailyLogNotifier(
    this._sessionManager, {
    Future<void> Function(int id)? cancelNotification,
  })  : _cancelNotification = cancelNotification,
        super(const {}) {
    _load();
  }

  /// Parses the persisted JSON object stored under [dailyLogStorageKey].
  static Map<String, DailyLogRecord> parseLogsMap(Map<String, dynamic> json) {
    final records = <String, DailyLogRecord>{};
    for (final entry in json.entries) {
      if (entry.value is Map<String, dynamic>) {
        records[entry.key] = DailyLogRecord.fromJson(
          entry.value as Map<String, dynamic>,
        );
      } else if (entry.value is Map) {
        records[entry.key] = DailyLogRecord.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
        );
      }
    }
    return records;
  }

  Map<String, DailyLogRecord> _readFromStorage({bool preserveCorrupt = false}) {
    final raw = _sessionManager.getRaw(dailyLogStorageKey);
    if (raw == null) return const {};
    try {
      final loaded = _sessionManager.getCachedObject<Map<String, DailyLogRecord>>(
        dailyLogStorageKey,
        parseLogsMap,
      );
      if (loaded != null) {
        return Map<String, DailyLogRecord>.unmodifiable(loaded);
      }
    } catch (e) {
      AppLogger.logWarning(
        'Error loading daily logs: $e',
        tag: 'DailyLogNotifier',
      );
      if (preserveCorrupt) {
        _sessionManager.preserveCorruptValue(
          name: 'daily_logs',
          rawValue: raw,
        );
      }
    }
    return const {};
  }

  void _load() {
    final loaded = _readFromStorage(preserveCorrupt: true);
    if (loaded.isNotEmpty) {
      state = loaded;
    }
  }

  Future<bool> toggleStep({
    required DateTime date,
    required bool isMorning,
    required int productId,
    required DayRoutine dayRoutine,
  }) async {
    final latest = _readFromStorage();
    final dateKey = StreakCalculator.dateKey(date);
    final current = latest[dateKey] ?? const DailyLogRecord();

    final amPlanIds = dayRoutine.am.map((step) => step.product.id).toSet();
    final pmPlanIds = dayRoutine.pm.map((step) => step.product.id).toSet();

    // Only keep IDs that belong to today's plan; deleted/removed IDs are ignored.
    final nextAm = current.amCheckedIds.intersection(amPlanIds);
    final nextPm = current.pmCheckedIds.intersection(pmPlanIds);

    final targetSet = isMorning ? nextAm : nextPm;
    final allowedIds = isMorning ? amPlanIds : pmPlanIds;
    if (!allowedIds.contains(productId)) {
      return true;
    }

    if (targetSet.contains(productId)) {
      targetSet.remove(productId);
    } else {
      targetSet.add(productId);
    }

    final done = DailyLogRecord.computeDone(
      amPlanIds: amPlanIds,
      pmPlanIds: pmPlanIds,
      amCheckedIds: nextAm,
      pmCheckedIds: nextPm,
    );

    final updated = Map<String, DailyLogRecord>.from(latest);
    updated[dateKey] = DailyLogRecord(
      amCheckedIds: Set<int>.unmodifiable(nextAm),
      pmCheckedIds: Set<int>.unmodifiable(nextPm),
      done: done,
      skipReason: current.skipReason,
      skinCheckIn: current.skinCheckIn,
    );

    try {
      await _persist(updated);
      state = Map<String, DailyLogRecord>.unmodifiable(updated);
      if (allowedIds.isNotEmpty &&
          targetSet.length == allowedIds.length &&
          dateKey == StreakCalculator.dateKey(DateTime.now())) {
        final slot = isMorning ? WidgetSlot.morning : WidgetSlot.night;
        await _cancelPendingSnooze(slot, cancelStreakPrompt: done);
      }
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting daily logs: $e',
        tag: 'DailyLogNotifier',
      );
      state = latest;
      return false;
    }
  }

  /// Marks every planned step in [slot] complete for [date], re-reading Hive
  /// first so concurrent writes never clobber existing log entries.
  Future<bool> markSlotDone({
    required DateTime date,
    required WidgetSlot slot,
    required DayRoutine dayRoutine,
  }) async {
    final latest = _readFromStorage();
    final updated = WidgetSummaryBuilder.markSlotDone(
      logs: latest,
      date: date,
      slot: slot,
      dayRoutine: dayRoutine,
    );
    final isToday =
        StreakCalculator.dateKey(date) == StreakCalculator.dateKey(DateTime.now());
    final todayDone = updated[StreakCalculator.dateKey(date)]?.done == true;
    if (identical(updated, latest)) {
      if (isToday) {
        await _cancelPendingSnooze(slot, cancelStreakPrompt: todayDone);
      }
      return true;
    }
    try {
      await _persist(updated);
      state = updated;
      if (isToday) {
        await _cancelPendingSnooze(slot, cancelStreakPrompt: todayDone);
      }
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting daily logs: $e',
        tag: 'DailyLogNotifier',
      );
      state = latest;
      return false;
    }
  }

  /// Recomputes `done` for [date] against [effectiveRoutine] after a single-day
  /// override is applied or undone.
  ///
  /// Keeps already-checked IDs intact when applying an override so Undo
  /// restores prior checks; when [pruneToEffective] is `true` (on Undo), drops
  /// checked IDs that no longer belong to the restored routine. When
  /// [clearSkipReason] is `true`, clears any stored `skipReason`.
  Future<bool> recomputeDoneForDate({
    required DateTime date,
    required DayRoutine effectiveRoutine,
    bool pruneToEffective = false,
    bool clearSkipReason = false,
  }) async {
    final latest = _readFromStorage();
    final dateKey = StreakCalculator.dateKey(date);
    final current = latest[dateKey];
    if (current == null) return true;

    final amPlanIds = effectiveRoutine.am.map((step) => step.product.id).toSet();
    final pmPlanIds = effectiveRoutine.pm.map((step) => step.product.id).toSet();
    final effectiveAm = current.amCheckedIds.intersection(amPlanIds);
    final effectivePm = current.pmCheckedIds.intersection(pmPlanIds);

    final nextAm = pruneToEffective ? effectiveAm : current.amCheckedIds;
    final nextPm = pruneToEffective ? effectivePm : current.pmCheckedIds;
    final done = DailyLogRecord.computeDone(
      amPlanIds: amPlanIds,
      pmPlanIds: pmPlanIds,
      amCheckedIds: effectiveAm,
      pmCheckedIds: effectivePm,
    );
    final nextSkipReason = clearSkipReason ? null : current.skipReason;

    if (done == current.done &&
        nextSkipReason == current.skipReason &&
        nextAm.length == current.amCheckedIds.length &&
        nextPm.length == current.pmCheckedIds.length) {
      return true;
    }

    final updated = Map<String, DailyLogRecord>.from(latest);
    if (nextAm.isEmpty &&
        nextPm.isEmpty &&
        !done &&
        nextSkipReason == null &&
        current.skinCheckIn.isEmpty) {
      updated.remove(dateKey);
    } else {
      updated[dateKey] = DailyLogRecord(
        amCheckedIds: Set<int>.unmodifiable(nextAm),
        pmCheckedIds: Set<int>.unmodifiable(nextPm),
        done: done,
        skipReason: nextSkipReason,
        skinCheckIn: current.skinCheckIn,
      );
    }

    try {
      await _persist(updated);
      state = Map<String, DailyLogRecord>.unmodifiable(updated);
      if (dateKey == StreakCalculator.dateKey(DateTime.now())) {
        if (amPlanIds.isNotEmpty && effectiveAm.length == amPlanIds.length) {
          await _cancelPendingSnooze(
            WidgetSlot.morning,
            cancelStreakPrompt: done,
          );
        }
        if (pmPlanIds.isNotEmpty && effectivePm.length == pmPlanIds.length) {
          await _cancelPendingSnooze(
            WidgetSlot.night,
            cancelStreakPrompt: done,
          );
        }
      }
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error recomputing daily log after override: $e',
        tag: 'DailyLogNotifier',
      );
      state = latest;
      return false;
    }
  }

  /// Sets or clears the optional skip reason tag for [date].
  ///
  /// A reason is only stored when [isSkipped] is `true` and [reason] is in
  /// [kSkipReasons]; passing `isSkipped: false` clears any existing reason.
  Future<bool> setSkipReason({
    required DateTime date,
    required String? reason,
    required bool isSkipped,
  }) async {
    if (reason != null && !DailyLogRecord.isValidSkipReason(reason)) {
      return false;
    }
    final nextReason = isSkipped ? reason : null;
    final latest = _readFromStorage();
    final dateKey = StreakCalculator.dateKey(date);
    final current = latest[dateKey] ?? const DailyLogRecord();
    if (current.skipReason == nextReason) return true;

    final updated = Map<String, DailyLogRecord>.from(latest);
    if (current.amCheckedIds.isEmpty &&
        current.pmCheckedIds.isEmpty &&
        !current.done &&
        nextReason == null &&
        current.skinCheckIn.isEmpty) {
      updated.remove(dateKey);
    } else {
      updated[dateKey] = current.copyWith(
        skipReason: nextReason,
        clearSkipReason: nextReason == null,
      );
    }

    try {
      await _persist(updated);
      state = Map<String, DailyLogRecord>.unmodifiable(updated);
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting skip reason: $e',
        tag: 'DailyLogNotifier',
      );
      state = latest;
      return false;
    }
  }

  /// Toggles an optional daily skin check-in [tag] for [date] without
  /// affecting checklist completion, streaks, or reminders.
  Future<bool> toggleSkinCheckInTag({
    required DateTime date,
    required String tag,
  }) async {
    if (!DailyLogRecord.isValidSkinCheckInTag(tag)) {
      return false;
    }
    final latest = _readFromStorage();
    final dateKey = StreakCalculator.dateKey(date);
    final current = latest[dateKey] ?? const DailyLogRecord();
    final nextTags = Set<String>.from(current.skinCheckIn);
    if (!nextTags.remove(tag)) {
      nextTags.add(tag);
    }
    return _persistSkinCheckIn(
      latest: latest,
      dateKey: dateKey,
      current: current,
      nextTags: nextTags,
    );
  }

  /// Clears all skin check-in tags for [date].
  Future<bool> clearSkinCheckIn({required DateTime date}) async {
    final latest = _readFromStorage();
    final dateKey = StreakCalculator.dateKey(date);
    final current = latest[dateKey];
    if (current == null || current.skinCheckIn.isEmpty) return true;
    return _persistSkinCheckIn(
      latest: latest,
      dateKey: dateKey,
      current: current,
      nextTags: const {},
    );
  }

  Future<bool> _persistSkinCheckIn({
    required Map<String, DailyLogRecord> latest,
    required String dateKey,
    required DailyLogRecord current,
    required Set<String> nextTags,
  }) async {
    final updated = Map<String, DailyLogRecord>.from(latest);
    if (current.amCheckedIds.isEmpty &&
        current.pmCheckedIds.isEmpty &&
        !current.done &&
        current.skipReason == null &&
        nextTags.isEmpty) {
      updated.remove(dateKey);
    } else {
      updated[dateKey] = current.copyWith(
        skinCheckIn: Set<String>.unmodifiable(nextTags),
      );
    }

    try {
      await _persist(updated);
      state = Map<String, DailyLogRecord>.unmodifiable(updated);
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting skin check-in: $e',
        tag: 'DailyLogNotifier',
      );
      state = latest;
      return false;
    }
  }

  Future<void> _cancelPendingSnooze(
    WidgetSlot slot, {
    bool cancelStreakPrompt = false,
  }) async {
    final cancel = _cancelNotification;
    if (cancel == null) return;
    for (final id in [
      RoutineNotificationActions.snoozeNotificationId(slot),
      RoutineNotificationActions.overrideOneShotNotificationId(slot),
      RoutineNotificationActions.followUpNotificationId(slot),
      RoutineNotificationActions.irritationOneShotNotificationId(
        dayIndex: 0,
        slot: slot,
      ),
      if (cancelStreakPrompt)
        RoutineNotificationActions.streakReminderNotificationId,
    ]) {
      try {
        await cancel(id);
      } catch (e) {
        AppLogger.logWarning(
          'Error cancelling pending notification $id for ${slot.name}: $e',
          tag: 'DailyLogNotifier',
        );
      }
    }
  }

  Future<void> _persist(Map<String, DailyLogRecord> records) async {
    await _sessionManager.storeObject<Map<String, DailyLogRecord>>(
      dailyLogStorageKey,
      records,
      (map) => {
        for (final entry in map.entries) entry.key: entry.value.toJson(),
      },
    );
  }
}
