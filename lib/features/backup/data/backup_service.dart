import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/data/routine_reminder_service.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/routine/presentation/providers/routine_plan_provider.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';

const String lastBackupStorageKey = 'am_pm_last_backup_at';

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

  Future<void> recordBackup(DateTime timestamp) async {
    state = timestamp;
    await _sessionManager.storeBuiltInType(
      lastBackupStorageKey,
      timestamp.toIso8601String(),
    );
  }
}

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(ref);
});

/// Handles offline JSON export (cache file + share sheet) and validated
/// restore (file picker -> decode -> Hive write -> provider & alarm refresh).
class BackupService {
  final Ref _ref;

  BackupService(this._ref);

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

  /// Replaces all persisted app data with an already-validated [backup],
  /// refreshes all Riverpod providers, and reschedules expiry and routine
  /// notifications. Returns `false` only if restored data has reminders enabled
  /// and notification permission was not granted.
  Future<bool> applyBackup(BackupData backup) async {
    final sessionManager = _ref.read(sessionManagerProvider);
    final notificationService = _ref.read(notificationServiceProvider);

    // 1. Cancel expiry notifications of current products before replacing them.
    final currentProducts = _ref.read(skinCareProductProvider);
    for (final product in currentProducts) {
      await notificationService.cancelNotificationById(product.id);
    }

    // 2. Write every restored key into Hive, writing products last.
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
    await sessionManager.storeObjectList<SkinCareProduct>(
      productsStorageKey,
      backup.products,
      (obj) => obj.toJson(),
    );

    // 3. Refresh all providers so every tab and theme updates immediately.
    _ref.invalidate(themeModeProvider);
    _ref.invalidate(routineConfigProvider);
    _ref.invalidate(reminderSettingsProvider);
    _ref.invalidate(dailyLogProvider);
    _ref.invalidate(skinCareProductProvider);
    _ref.invalidate(routinePlanProvider);

    // 4. Reschedule expiry notifications and routine reminders for restored data.
    await _ref
        .read(skinCareProductProvider.notifier)
        .rescheduleExpiryNotifications();
    await _ref.read(routineReminderServiceProvider).reschedule(
          settings: _ref.read(reminderSettingsProvider),
          plan: _ref.read(routinePlanProvider),
        );

    final hasReminders = backup.reminderSettings.morningEnabled ||
        backup.reminderSettings.nightEnabled ||
        backup.products.any(
          (p) => p.expiryDate != null && p.expiryReminder != null,
        );
    if (!hasReminders) return true;
    return notificationService.requestNotificationPermission();
  }
}
