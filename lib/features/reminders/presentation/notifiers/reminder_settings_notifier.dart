import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/reminders/data/routine_reminder_service.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';

const String reminderSettingsStorageKey = 'am_pm_reminder_settings';

final reminderSettingsProvider =
    StateNotifierProvider<ReminderSettingsNotifier, ReminderSettings>((ref) {
  final sessionManager = ref.read(sessionManagerProvider);
  final notificationService = ref.read(notificationServiceProvider);
  return ReminderSettingsNotifier(sessionManager, notificationService);
});

/// Keeps scheduled daily routine reminders in sync on app start, whenever
/// reminder settings change, or whenever the Shelf product list changes.
final reminderSchedulerProvider = Provider<void>((ref) {
  final settings = ref.watch(reminderSettingsProvider);
  ref.watch(skinCareProductProvider);
  final plan = ref.watch(routinePlanProvider);
  final service = ref.read(routineReminderServiceProvider);
  service.reschedule(settings: settings, plan: plan);
});

class ReminderSettingsNotifier extends StateNotifier<ReminderSettings> {
  final SessionManager _sessionManager;
  final LocalNotificationService _notificationService;

  ReminderSettingsNotifier(this._sessionManager, this._notificationService)
      : super(const ReminderSettings()) {
    _load();
  }

  void _load() {
    try {
      final cached = _sessionManager.getCachedObject<ReminderSettings>(
        reminderSettingsStorageKey,
        ReminderSettings.fromJson,
      );
      if (cached != null) {
        final now = DateTime.now();
        if (cached.pausedUntil != null && !cached.isPausedOn(now)) {
          state = cached.copyWith(clearPausedUntil: true);
          _persist(state);
        } else {
          state = cached;
        }
      }
    } catch (e) {
      AppLogger.logWarning(
        'Error loading reminder settings: $e',
        tag: 'ReminderSettingsNotifier',
      );
    }
  }

  Future<void> _persist(ReminderSettings settings) async {
    try {
      await _sessionManager.storeObject<ReminderSettings>(
        reminderSettingsStorageKey,
        settings,
        (obj) => obj.toJson(),
      );
    } catch (e) {
      AppLogger.logWarning(
        'Error persisting reminder settings: $e',
        tag: 'ReminderSettingsNotifier',
      );
    }
  }

  /// Toggles the Morning reminder. Requests notification permission when
  /// enabling; returns false if permission was denied.
  Future<bool> setMorningEnabled(bool enabled) async {
    if (enabled) {
      final granted = await _notificationService.requestNotificationPermission();
      if (!granted) {
        state = state.copyWith(morningEnabled: false);
        await _persist(state);
        return false;
      }
    }

    state = state.copyWith(morningEnabled: enabled);
    await _persist(state);
    return true;
  }

  /// Toggles the Night reminder. Requests notification permission when
  /// enabling; returns false if permission was denied.
  Future<bool> setNightEnabled(bool enabled) async {
    if (enabled) {
      final granted = await _notificationService.requestNotificationPermission();
      if (!granted) {
        state = state.copyWith(nightEnabled: false);
        await _persist(state);
        return false;
      }
    }

    state = state.copyWith(nightEnabled: enabled);
    await _persist(state);
    return true;
  }

  Future<void> setMorningTime(ReminderTime time) async {
    state = state.copyWith(morningTime: time);
    await _persist(state);
  }

  Future<void> setNightTime(ReminderTime time) async {
    state = state.copyWith(nightTime: time);
    await _persist(state);
  }

  /// Pauses routine reminders for [days] calendar days starting today and
  /// records those dates so they do not break the streak.
  Future<void> pauseForDays(int days, {DateTime? now}) async {
    if (days <= 0) return;
    final base = now ?? DateTime.now();
    final today = DateTime(base.year, base.month, base.day);
    final resumeDate = DateTime(today.year, today.month, today.day + days);

    final updatedPausedDates = Set<String>.from(state.pausedDates);
    for (var i = 0; i < days; i++) {
      final pausedDay = DateTime(today.year, today.month, today.day + i);
      updatedPausedDates.add(StreakCalculator.dateKey(pausedDay));
    }

    state = state.copyWith(
      pausedUntil: resumeDate,
      pausedDates: updatedPausedDates,
    );
    await _persist(state);
  }

  /// Ends an active pause immediately and reschedules reminders normally.
  /// Past paused dates remain stored so historical streaks stay intact.
  Future<void> resumeReminders({DateTime? now}) async {
    final base = now ?? DateTime.now();
    final todayKey = StreakCalculator.dateKey(
      DateTime(base.year, base.month, base.day),
    );
    final updatedPausedDates = {
      for (final dateKey in state.pausedDates)
        if (dateKey.compareTo(todayKey) < 0) dateKey,
    };

    state = state.copyWith(
      clearPausedUntil: true,
      pausedDates: updatedPausedDates,
    );
    await _persist(state);
  }

  /// Clears [ReminderSettings.pausedUntil] once the resume date has arrived,
  /// restoring weekly repetition without losing historical [pausedDates].
  Future<void> clearExpiredPauseIfNeeded({DateTime? now}) async {
    final currentNow = now ?? DateTime.now();
    if (state.pausedUntil != null && !state.isPausedOn(currentNow)) {
      state = state.copyWith(clearPausedUntil: true);
      await _persist(state);
    }
  }
}
