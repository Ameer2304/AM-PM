import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/data/routine_reminder_service.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/irritation_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

const String reminderSettingsStorageKey = 'am_pm_reminder_settings';

/// Outcome of toggling Morning or Night reminders.
enum ReminderToggleResult {
  saved,
  permissionDenied,
  saveFailed,
}

final reminderSettingsProvider =
    StateNotifierProvider<ReminderSettingsNotifier, ReminderSettings>((ref) {
  final sessionManager = ref.read(sessionManagerProvider);
  final notificationService = ref.read(notificationServiceProvider);
  return ReminderSettingsNotifier(sessionManager, notificationService);
});

/// Keeps scheduled daily routine reminders in sync on app start, whenever
/// reminder settings change, whenever today's overrides change, whenever
/// Irritation Mode changes, or whenever the Shelf product list changes.
final reminderSchedulerProvider = Provider<void>((ref) {
  final settings = ref.watch(reminderSettingsProvider);
  final products = ref.watch(skinCareProductProvider);
  final config = ref.watch(routineConfigProvider);
  final plan = ref.watch(routinePlanProvider);
  final overrides = ref.watch(dayOverridesProvider);
  final irritationMode = ref.watch(irritationModeProvider);
  final service = ref.read(routineReminderServiceProvider);
  // Read (not watch) daily logs so checkbox taps never trigger full 14-alarm
  // reschedules, while unrelated reschedules avoid resurrecting a completed
  // slot's override one-shot.
  final logs = ref.read(dailyLogProvider);

  final now = DateTime.now();
  final todayOverride = overrides[StreakCalculator.dateKey(now)];
  final todayEffectiveRoutine = IrritationModeResolver.resolveEffectiveDay(
    plan: plan,
    products: products,
    date: now,
    mode: irritationMode,
    dayOverride: todayOverride,
    config: config,
  );
  service.reschedule(
    settings: settings,
    plan: plan,
    irritationMode: irritationMode,
    todayOverride: todayOverride,
    todayEffectiveRoutine: todayEffectiveRoutine,
    isMorningDoneToday: RoutineNotificationActions.isSlotDone(
      logs: logs,
      date: now,
      slot: WidgetSlot.morning,
      dayRoutine: todayEffectiveRoutine,
    ),
    isNightDoneToday: RoutineNotificationActions.isSlotDone(
      logs: logs,
      date: now,
      slot: WidgetSlot.night,
      dayRoutine: todayEffectiveRoutine,
    ),
  );
});

class ReminderSettingsNotifier extends StateNotifier<ReminderSettings> {
  final SessionManager _sessionManager;
  final LocalNotificationService _notificationService;

  ReminderSettingsNotifier(this._sessionManager, this._notificationService)
      : super(const ReminderSettings()) {
    _load();
  }

  void _load() {
    final raw = _sessionManager.getRaw(reminderSettingsStorageKey);
    if (raw == null) return;
    try {
      final cached = _sessionManager.getCachedObject<ReminderSettings>(
        reminderSettingsStorageKey,
        ReminderSettings.fromJson,
      );
      if (cached != null) {
        final now = DateTime.now();
        if (cached.pausedUntil != null && !cached.isPausedOn(now)) {
          final cleared = cached.copyWith(clearPausedUntil: true);
          state = cleared;
          _persist(cleared).catchError((Object e) {
            AppLogger.logWarning(
              'Error clearing expired pause on startup: $e',
              tag: 'ReminderSettingsNotifier',
            );
          });
        } else {
          state = cached;
        }
      }
    } catch (e) {
      AppLogger.logWarning(
        'Error loading reminder settings: $e',
        tag: 'ReminderSettingsNotifier',
      );
      _sessionManager.preserveCorruptValue(
        name: 'reminder_settings',
        rawValue: raw,
      );
    }
  }

  Future<void> _persist(ReminderSettings settings) async {
    await _sessionManager.storeObject<ReminderSettings>(
      reminderSettingsStorageKey,
      settings,
      (obj) => obj.toJson(),
    );
  }

  Future<bool> _saveNext(ReminderSettings next) async {
    try {
      await _persist(next);
      state = next;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting reminder settings: $e',
        tag: 'ReminderSettingsNotifier',
      );
      return false;
    }
  }

  /// Toggles the Morning reminder. Requests notification permission when
  /// enabling.
  Future<ReminderToggleResult> setMorningEnabled(bool enabled) async {
    if (enabled) {
      final granted = await _notificationService.requestNotificationPermission();
      if (!granted) {
        if (state.morningEnabled) {
          await _saveNext(state.copyWith(morningEnabled: false));
        }
        return ReminderToggleResult.permissionDenied;
      }
    }

    final saved = await _saveNext(state.copyWith(morningEnabled: enabled));
    return saved
        ? ReminderToggleResult.saved
        : ReminderToggleResult.saveFailed;
  }

  /// Toggles the Night reminder. Requests notification permission when
  /// enabling.
  Future<ReminderToggleResult> setNightEnabled(bool enabled) async {
    if (enabled) {
      final granted = await _notificationService.requestNotificationPermission();
      if (!granted) {
        if (state.nightEnabled) {
          await _saveNext(state.copyWith(nightEnabled: false));
        }
        return ReminderToggleResult.permissionDenied;
      }
    }

    final saved = await _saveNext(state.copyWith(nightEnabled: enabled));
    return saved
        ? ReminderToggleResult.saved
        : ReminderToggleResult.saveFailed;
  }

  Future<bool> setMorningTime(ReminderTime time) async {
    return _saveNext(state.copyWith(morningTime: time));
  }

  Future<bool> setNightTime(ReminderTime time) async {
    return _saveNext(state.copyWith(nightTime: time));
  }

  Future<bool> setWeekendTimesEnabled(bool enabled) async {
    return _saveNext(state.copyWith(weekendTimesEnabled: enabled));
  }

  Future<bool> setWeekendMorningTime(ReminderTime time) async {
    return _saveNext(state.copyWith(weekendMorningTime: time));
  }

  Future<bool> setWeekendNightTime(ReminderTime time) async {
    return _saveNext(state.copyWith(weekendNightTime: time));
  }

  Future<bool> setQuietHoursEnabled(bool enabled) async {
    return _saveNext(state.copyWith(quietHoursEnabled: enabled));
  }

  Future<bool> setQuietHoursStart(ReminderTime time) async {
    return _saveNext(state.copyWith(quietHoursStart: time));
  }

  Future<bool> setQuietHoursEnd(ReminderTime time) async {
    return _saveNext(state.copyWith(quietHoursEnd: time));
  }

  /// Toggles the 30-minute follow-up nudge for unchecked slots (`AMPM-045`).
  Future<bool> setFollowUpEnabled(bool enabled) async {
    return _saveNext(state.copyWith(followUpEnabled: enabled));
  }

  /// Toggles the midday sunscreen reapply reminder (`AMPM-047`). Requests
  /// notification permission when enabling.
  Future<ReminderToggleResult> setSunscreenReapplyEnabled(bool enabled) async {
    if (enabled) {
      final granted = await _notificationService.requestNotificationPermission();
      if (!granted) {
        if (state.sunscreenReapplyEnabled) {
          await _saveNext(state.copyWith(sunscreenReapplyEnabled: false));
        }
        return ReminderToggleResult.permissionDenied;
      }
    }
    final saved =
        await _saveNext(state.copyWith(sunscreenReapplyEnabled: enabled));
    return saved
        ? ReminderToggleResult.saved
        : ReminderToggleResult.saveFailed;
  }

  Future<bool> setSunscreenReapplyTime(ReminderTime time) async {
    return _saveNext(state.copyWith(sunscreenReapplyTime: time));
  }

  /// Toggles the evening "streak at risk" prompt (`AMPM-048`). Requests
  /// notification permission when enabling.
  Future<ReminderToggleResult> setStreakReminderEnabled(bool enabled) async {
    if (enabled) {
      final granted = await _notificationService.requestNotificationPermission();
      if (!granted) {
        if (state.streakReminderEnabled) {
          await _saveNext(state.copyWith(streakReminderEnabled: false));
        }
        return ReminderToggleResult.permissionDenied;
      }
    }
    final saved =
        await _saveNext(state.copyWith(streakReminderEnabled: enabled));
    return saved
        ? ReminderToggleResult.saved
        : ReminderToggleResult.saveFailed;
  }

  Future<bool> setStreakReminderTime(ReminderTime time) async {
    return _saveNext(state.copyWith(streakReminderTime: time));
  }

  /// Pauses routine reminders for [days] calendar days starting today and
  /// records those dates so they do not break the streak.
  Future<bool> pauseForDays(int days, {DateTime? now}) async {
    if (days <= 0) return true;
    final base = now ?? DateTime.now();
    final today = DateTime(base.year, base.month, base.day);
    final resumeDate = DateTime(today.year, today.month, today.day + days);

    final updatedPausedDates = Set<String>.from(state.pausedDates);
    for (var i = 0; i < days; i++) {
      final pausedDay = DateTime(today.year, today.month, today.day + i);
      updatedPausedDates.add(StreakCalculator.dateKey(pausedDay));
    }

    return _saveNext(
      state.copyWith(
        pausedUntil: resumeDate,
        pausedDates: updatedPausedDates,
      ),
    );
  }

  /// Ends an active pause immediately and reschedules reminders normally.
  /// Past paused dates remain stored so historical streaks stay intact.
  Future<bool> resumeReminders({DateTime? now}) async {
    final base = now ?? DateTime.now();
    final todayKey = StreakCalculator.dateKey(
      DateTime(base.year, base.month, base.day),
    );
    final updatedPausedDates = {
      for (final dateKey in state.pausedDates)
        if (dateKey.compareTo(todayKey) < 0) dateKey,
    };

    return _saveNext(
      state.copyWith(
        clearPausedUntil: true,
        pausedDates: updatedPausedDates,
      ),
    );
  }

  /// Clears [ReminderSettings.pausedUntil] once the resume date has arrived,
  /// restoring weekly repetition without losing historical [pausedDates].
  Future<bool> clearExpiredPauseIfNeeded({DateTime? now}) async {
    final currentNow = now ?? DateTime.now();
    if (state.pausedUntil != null && !state.isPausedOn(currentNow)) {
      return _saveNext(state.copyWith(clearPausedUntil: true));
    }
    return true;
  }
}
