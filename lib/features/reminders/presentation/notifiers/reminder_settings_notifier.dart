import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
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
        state = cached;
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
}
