import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

const String dayOverridesStorageKey = 'am_pm_day_overrides';

final dayOverridesProvider = StateNotifierProvider<DayOverridesNotifier,
    Map<String, DaySlotOverrides>>((ref) {
  final sessionManager = ref.read(sessionManagerProvider);
  final notificationService = ref.read(notificationServiceProvider);
  return DayOverridesNotifier(
    sessionManager,
    cancelNotification: notificationService.cancelNotificationById,
  );
});

/// Persists single-day Morning/Night overrides in Hive under
/// [dayOverridesStorageKey], pruning entries older than 60 days on load.
class DayOverridesNotifier
    extends StateNotifier<Map<String, DaySlotOverrides>> {
  final SessionManager _sessionManager;
  final Future<void> Function(int id)? _cancelNotification;
  final DateTime Function() _now;

  DayOverridesNotifier(
    this._sessionManager, {
    Future<void> Function(int id)? cancelNotification,
    DateTime Function()? now,
  })  : _cancelNotification = cancelNotification,
        _now = now ?? DateTime.now,
        super(const {}) {
    _load();
  }

  void _load() {
    final raw = _sessionManager.getRaw(dayOverridesStorageKey);
    if (raw == null) return;
    try {
      final parsed = DayOverrideCodec.tryFromStorageJsonString(raw);
      if (parsed == null) {
        _sessionManager.preserveCorruptValue(
          name: 'day_overrides',
          rawValue: raw,
        );
        return;
      }
      final pruned = DayOverrideCodec.pruneOldEntries(parsed, today: _now());
      state = pruned;
      if (pruned.length != parsed.length) {
        _persist(pruned).catchError((Object e) {
          AppLogger.logWarning(
            'Error persisting pruned day overrides on startup: $e',
            tag: 'DayOverridesNotifier',
          );
        });
      }
    } catch (e) {
      AppLogger.logWarning(
        'Error loading day overrides: $e',
        tag: 'DayOverridesNotifier',
      );
      _sessionManager.preserveCorruptValue(
        name: 'day_overrides',
        rawValue: raw,
      );
    }
  }

  Future<void> _persist(Map<String, DaySlotOverrides> overrides) async {
    await _sessionManager.storeObject<Map<String, DaySlotOverrides>>(
      dayOverridesStorageKey,
      overrides,
      DayOverrideCodec.toJsonMap,
    );
  }

  /// Sets [override] for [slot] on [date] (or clears it when `null`).
  /// Persists before mutating state so failed saves keep prior state intact.
  Future<bool> setSlotOverride({
    required DateTime date,
    required WidgetSlot slot,
    required SlotOverride? override,
  }) async {
    if (slot == WidgetSlot.morning &&
        override != null &&
        !override.isAllowedForMorning) {
      return false;
    }

    final dateKey = StreakCalculator.dateKey(date);
    final currentDay = state[dateKey] ?? const DaySlotOverrides();
    final nextDay = currentDay.withSlot(slot, override);

    final next = Map<String, DaySlotOverrides>.from(state);
    if (nextDay.isEmpty) {
      next.remove(dateKey);
    } else {
      next[dateKey] = nextDay;
    }

    final immutableNext = Map<String, DaySlotOverrides>.unmodifiable(next);
    try {
      await _persist(immutableNext);
      state = immutableNext;
      if (dateKey == StreakCalculator.dateKey(_now())) {
        if (override == SlotOverride.skipSlot) {
          await _cancelNotificationSafe(
            RoutineNotificationActions.snoozeNotificationId(slot),
          );
          await _cancelNotificationSafe(
            RoutineNotificationActions.overrideOneShotNotificationId(slot),
          );
        } else if (override == null) {
          await _cancelNotificationSafe(
            RoutineNotificationActions.overrideOneShotNotificationId(slot),
          );
        }
      }
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting day overrides: $e',
        tag: 'DayOverridesNotifier',
      );
      return false;
    }
  }

  Future<bool> clearSlotOverride({
    required DateTime date,
    required WidgetSlot slot,
  }) {
    return setSlotOverride(date: date, slot: slot, override: null);
  }

  /// Clears tonight's swap if it is a strong-active swap (`swap_retinol` or
  /// `swap_aha`), called when Irritation Mode starts.
  Future<bool> dropStrongNightSwapForDate(DateTime date) async {
    final dateKey = StreakCalculator.dateKey(date);
    final nightOverride = state[dateKey]?.night;
    if (nightOverride == null || !nightOverride.isStrongSwap) {
      return true;
    }
    return setSlotOverride(
      date: date,
      slot: WidgetSlot.night,
      override: null,
    );
  }

  Future<void> _cancelNotificationSafe(int id) async {
    final cancel = _cancelNotification;
    if (cancel == null) return;
    try {
      await cancel(id);
    } catch (e) {
      AppLogger.logWarning(
        'Error cancelling notification $id for day override: $e',
        tag: 'DayOverridesNotifier',
      );
    }
  }
}
