import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/history_calendar.dart';
import 'package:am_pm/features/daily_log/domain/history_csv_formatter.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/skin_diary_notifier.dart';
import 'package:am_pm/features/reminders/data/routine_reminder_service.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/irritation_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_templates_notifier.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/avoid_list_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/ingredient_notes_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/wishlist_notifier.dart';
import 'package:am_pm/features/widget/data/home_widget_service.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

const String lastBackupStorageKey = 'am_pm_last_backup_at';

/// Outcome of [BackupService.applyBackup].
enum BackupRestoreStatus {
  success,
  successNotificationsDenied,
  failedRolledBack,
}

final lastBackupProvider =
    StateNotifierProvider<LastBackupNotifier, DateTime?>((ref) {
  final sessionManager = ref.read(sessionManagerProvider);
  return LastBackupNotifier(sessionManager);
});

class LastBackupNotifier extends StateNotifier<DateTime?> {
  final SessionManager _sessionManager;

  LastBackupNotifier(this._sessionManager)
      : super(_loadInitial(_sessionManager));

  static DateTime? _loadInitial(SessionManager sessionManager) {
    final raw = sessionManager.getRaw(lastBackupStorageKey);
    return raw is String ? DateTime.tryParse(raw) : null;
  }

  Future<bool> recordBackup(DateTime timestamp) async {
    try {
      await _sessionManager.storeBuiltInType(
        lastBackupStorageKey,
        timestamp.toIso8601String(),
      );
      state = timestamp;
      return true;
    } catch (e) {
      AppLogger.logWarning(
        'Error persisting last backup timestamp: $e',
        tag: 'LastBackupNotifier',
      );
      return false;
    }
  }
}

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(ref);
});

/// Handles offline JSON export (cache file + share sheet) and validated
/// atomic restore (snapshot -> Hive write -> rollback on failure -> refresh).
class BackupService {
  /// Every Hive key overwritten by [applyBackup] (`pausedDates` is stored
  /// inside [reminderSettingsStorageKey]).
  static const List<String> restoredStorageKeys = [
    themeStorageKey,
    routineConfigStorageKey,
    reminderSettingsStorageKey,
    dailyLogStorageKey,
    dayOverridesStorageKey,
    irritationModeStorageKey,
    avoidListStorageKey,
    skinDiaryStorageKey,
    wishlistStorageKey,
    routineTemplatesStorageKey,
    ingredientNotesStorageKey,
    productsStorageKey,
  ];

  final Ref _ref;
  final SessionManager? _sessionManagerOverride;

  BackupService(this._ref, {SessionManager? sessionManager})
      : _sessionManagerOverride = sessionManager;

  SessionManager get _storage =>
      _sessionManagerOverride ?? _ref.read(sessionManagerProvider);

  /// Exports all user data to `am_pm_backup_YYYY-MM-DD.json` in the app cache
  /// directory and opens the platform share sheet. Persists the "last backup"
  /// timestamp only when the share sheet reports success.
  Future<ShareResultStatus> exportBackup() async {
    final now = DateTime.now();
    final backup = BackupData(
      exportedAt: now,
      products: _ref.read(skinCareProductProvider),
      dailyLogs: _ref.read(dailyLogProvider),
      reminderSettings: _ref.read(reminderSettingsProvider),
      themeMode: _ref.read(themeModeProvider).name,
      routineConfig: _ref.read(routineConfigProvider),
      dayOverrides: _ref.read(dayOverridesProvider),
      irritationMode: _ref.read(irritationModeProvider),
      avoidList: _ref.read(avoidListProvider),
      skinDiary: _ref.read(skinDiaryProvider),
      wishlist: _ref.read(wishlistProvider),
      routineTemplates: _ref
          .read(routineTemplatesProvider)
          .where((t) => !t.isBuiltIn)
          .toList(),
      ingredientNotes: _ref.read(ingredientNotesProvider),
    );

    final jsonString = BackupCodec.encode(backup);
    final fileName = 'am_pm_backup_${StreakCalculator.dateKey(now)}.json';
    // Directory.systemTemp maps to Context.getCacheDir() on Android.
    final file = File('${Directory.systemTemp.path}/$fileName');
    await file.writeAsString(jsonString, flush: true);

    final result = await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(file.path, mimeType: 'application/json', name: fileName),
        ],
        subject: 'AM/PM Backup',
      ),
    );

    if (result.status == ShareResultStatus.success) {
      await _ref.read(lastBackupProvider.notifier).recordBackup(DateTime.now());
    }
    return result.status;
  }

  /// Exports daily history to `am_pm_history_YYYY-MM-DD.csv` in the app cache
  /// directory and opens the platform share sheet. Returns `null` when there is
  /// no logged history yet.
  Future<ShareResultStatus?> exportHistoryCsv({DateTime? now}) async {
    final currentNow = now ?? DateTime.now();
    final logs = _ref.read(dailyLogProvider);
    if (HistoryCalendarBuilder.firstLoggedDate(logs, currentNow) == null) {
      return null;
    }
    final reminderSettings = _ref.read(reminderSettingsProvider);
    final dayOverrides = _ref.read(dayOverridesProvider);
    final csv = HistoryCsvFormatter.format(
      logs: logs,
      pausedDates: reminderSettings.pausedDates,
      dayOverrides: dayOverrides,
      today: currentNow,
    );

    final fileName = 'am_pm_history_${StreakCalculator.dateKey(currentNow)}.csv';
    // Directory.systemTemp maps to Context.getCacheDir() on Android.
    final file = File('${Directory.systemTemp.path}/$fileName');
    await file.writeAsString(csv, encoding: utf8, flush: true);

    final result = await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(file.path, mimeType: 'text/csv', name: fileName),
        ],
        subject: 'AM/PM History',
      ),
    );
    return result.status;
  }

  /// Opens the system file picker for JSON files and validates the chosen file.
  /// Returns `null` if the user canceled the picker.
  Future<BackupDecodeResult?> pickAndDecodeBackup() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked == null) return null;

    try {
      final bytes = await picked.readAsBytes();
      final content = utf8.decode(bytes);
      return BackupCodec.decode(content);
    } catch (e) {
      AppLogger.logWarning('Error reading backup file: $e', tag: 'BackupService');
      return const BackupDecodeError(
        BackupDecodeFailure(
          BackupDecodeFailureType.notJson,
          'Could not read file as UTF-8 text',
        ),
      );
    }
  }

  void _reloadProviders() {
    _ref.invalidate(themeModeProvider);
    _ref.invalidate(routineConfigProvider);
    _ref.invalidate(reminderSettingsProvider);
    _ref.invalidate(dailyLogProvider);
    _ref.invalidate(dayOverridesProvider);
    _ref.invalidate(irritationModeProvider);
    _ref.invalidate(avoidListProvider);
    _ref.invalidate(skinDiaryProvider);
    _ref.invalidate(wishlistProvider);
    _ref.invalidate(routineTemplatesProvider);
    _ref.invalidate(ingredientNotesProvider);
    _ref.invalidate(skinCareProductProvider);
    _ref.invalidate(routinePlanProvider);
  }

  /// Atomically replaces all persisted app data with an already-validated
  /// [backup]. Snapshots every touched Hive key before writing and restores
  /// the snapshot (best-effort, per key) if any write throws.
  ///
  /// Only after all writes succeed does it reschedule notifications, request
  /// notification permission (when reminders are enabled), and refresh the
  /// home screen widget.
  Future<BackupRestoreStatus> applyBackup(
    BackupData backup, {
    DateTime? now,
  }) async {
    final sessionManager = _storage;
    final notificationService = _ref.read(notificationServiceProvider);
    final previousProducts = _ref.read(skinCareProductProvider);
    final currentNow = now ?? DateTime.now();

    // 1. Snapshot current raw values for every key this restore will touch.
    final snapshot = <String, dynamic>{
      for (final key in restoredStorageKeys) key: sessionManager.getRaw(key),
    };

    // 2. Write every restored key into Hive, writing products last.
    try {
      await sessionManager.storeBuiltInType(themeStorageKey, backup.themeMode);
      await sessionManager.storeObject<RoutineConfig>(
        routineConfigStorageKey,
        backup.routineConfig,
        (obj) => obj.toJson(),
      );
      await sessionManager.storeObject<ReminderSettings>(
        reminderSettingsStorageKey,
        backup.reminderSettings,
        (obj) => obj.toJson(),
      );
      await sessionManager.storeObject<Map<String, DailyLogRecord>>(
        dailyLogStorageKey,
        backup.dailyLogs,
        (map) => {
          for (final entry in map.entries) entry.key: entry.value.toJson(),
        },
      );
      await sessionManager.storeObject<Map<String, DaySlotOverrides>>(
        dayOverridesStorageKey,
        backup.dayOverrides,
        DayOverrideCodec.toJsonMap,
      );
      final restoredMode = backup.irritationMode;
      if (restoredMode != null && !restoredMode.isExpiredOn(currentNow)) {
        await sessionManager.storeObject<IrritationMode>(
          irritationModeStorageKey,
          restoredMode,
          (obj) => obj.toJson(),
        );
      } else {
        await sessionManager.deleteStoredBuiltInType(irritationModeStorageKey);
      }
      if (backup.avoidList.isNotEmpty) {
        await sessionManager.storeBuiltInType(
          avoidListStorageKey,
          jsonEncode(backup.avoidList),
        );
      } else {
        await sessionManager.deleteStoredBuiltInType(avoidListStorageKey);
      }
      if (backup.skinDiary.isNotEmpty) {
        await sessionManager.storeBuiltInType(
          skinDiaryStorageKey,
          jsonEncode(backup.skinDiary.map((e) => e.toJson()).toList()),
        );
      } else {
        await sessionManager.deleteStoredBuiltInType(skinDiaryStorageKey);
      }
      if (backup.wishlist.isNotEmpty) {
        await sessionManager.storeBuiltInType(
          wishlistStorageKey,
          jsonEncode(backup.wishlist.map((e) => e.toJson()).toList()),
        );
      } else {
        await sessionManager.deleteStoredBuiltInType(wishlistStorageKey);
      }
      if (backup.routineTemplates.isNotEmpty) {
        await sessionManager.storeBuiltInType(
          routineTemplatesStorageKey,
          jsonEncode(backup.routineTemplates.map((e) => e.toJson()).toList()),
        );
      } else {
        await sessionManager.deleteStoredBuiltInType(routineTemplatesStorageKey);
      }
      if (backup.ingredientNotes.isNotEmpty) {
        await sessionManager.storeBuiltInType(
          ingredientNotesStorageKey,
          jsonEncode(backup.ingredientNotes),
        );
      } else {
        await sessionManager.deleteStoredBuiltInType(ingredientNotesStorageKey);
      }
      await sessionManager.storeObjectList<SkinCareProduct>(
        productsStorageKey,
        backup.products,
        (obj) => obj.toJson(),
      );
    } catch (e) {
      AppLogger.logError(
        'Backup restore write failed; rolling back snapshot: $e',
        tag: 'BackupService',
      );
      for (final entry in snapshot.entries) {
        try {
          if (entry.value == null) {
            await sessionManager.deleteStoredBuiltInType(entry.key);
          } else {
            await sessionManager.putRaw(entry.key, entry.value);
          }
        } catch (rollbackError) {
          AppLogger.logError(
            'Rollback failed for ${entry.key}: $rollbackError',
            tag: 'BackupService',
          );
        }
      }
      _reloadProviders();
      return BackupRestoreStatus.failedRolledBack;
    }

    // 3. All writes succeeded: cancel old expiry alarms, reload providers,
    //    reschedule notifications, and refresh the home screen widget.
    for (final product in previousProducts) {
      await notificationService.cancelNotificationById(product.id);
    }

    _reloadProviders();

    final restoredProducts = _ref.read(skinCareProductProvider);
    final restoredConfig = _ref.read(routineConfigProvider);
    final restoredPlan = _ref.read(routinePlanProvider);
    final restoredSettings = _ref.read(reminderSettingsProvider);
    final restoredOverrides = _ref.read(dayOverridesProvider);
    final restoredIrritationMode = _ref.read(irritationModeProvider);
    final todayOverride =
        restoredOverrides[StreakCalculator.dateKey(currentNow)];
    final todayEffectiveRoutine = IrritationModeResolver.resolveEffectiveDay(
      plan: restoredPlan,
      products: restoredProducts,
      date: currentNow,
      mode: restoredIrritationMode,
      dayOverride: todayOverride,
      config: restoredConfig,
    );

    await _ref
        .read(skinCareProductProvider.notifier)
        .rescheduleExpiryNotifications();
    final restoredLogs = _ref.read(dailyLogProvider);
    await _ref.read(routineReminderServiceProvider).reschedule(
          settings: restoredSettings,
          plan: restoredPlan,
          irritationMode: restoredIrritationMode,
          todayOverride: todayOverride,
          todayEffectiveRoutine: todayEffectiveRoutine,
          isMorningDoneToday: RoutineNotificationActions.isSlotDone(
            logs: restoredLogs,
            date: currentNow,
            slot: WidgetSlot.morning,
            dayRoutine: todayEffectiveRoutine,
          ),
          isNightDoneToday: RoutineNotificationActions.isSlotDone(
            logs: restoredLogs,
            date: currentNow,
            slot: WidgetSlot.night,
            dayRoutine: todayEffectiveRoutine,
          ),
        );

    final excusedDates = restoredSettings.pausedDates.union(
      DayOverrideCodec.fullySkippedDates(restoredOverrides),
    );
    final widgetSnapshot = WidgetSummaryBuilder.buildDaySnapshot(
      plan: restoredPlan,
      logs: _ref.read(dailyLogProvider),
      pausedDates: excusedDates,
      themeMode: _ref.read(themeModeProvider).name,
      now: currentNow,
      effectiveDayRoutine: todayEffectiveRoutine,
      morningSkipped: todayOverride?.isMorningSkipped == true,
      nightSkipped: todayOverride?.isNightSkipped == true,
      products: backup.products,
    );
    await _ref.read(homeWidgetServiceProvider).pushSnapshot(widgetSnapshot);

    final hasReminders = backup.reminderSettings.hasAnyReminderEnabled ||
        backup.products.any(
          (p) => p.expiryDate != null && p.expiryReminder != null,
        );
    if (!hasReminders) return BackupRestoreStatus.success;

    final granted = await notificationService.requestNotificationPermission();
    return granted
        ? BackupRestoreStatus.success
        : BackupRestoreStatus.successNotificationsDenied;
  }
}
