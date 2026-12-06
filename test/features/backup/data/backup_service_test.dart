import 'dart:convert';

import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/backup/data/backup_service.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/data/routine_reminder_service.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/irritation_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/track_product/domain/entities/expiry_reminder.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeKeyValueStore implements KeyValueStore {
  final Map<String, dynamic> data;
  int? failOnWriteNumber;
  int writeAttempts = 0;

  _FakeKeyValueStore([Map<String, dynamic>? initial])
      : data = Map<String, dynamic>.from(initial ?? const {});

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys.toList();

  @override
  Future<void> putRaw(String key, dynamic value) async {
    writeAttempts++;
    if (failOnWriteNumber != null && writeAttempts == failOnWriteNumber) {
      throw StateError('Simulated write failure on write #$writeAttempts');
    }
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    data.remove(key);
  }
}

class _FakeNotificationService extends LocalNotificationService {
  final List<int> canceledIds = [];
  final List<int> scheduledExpiryIds = [];
  bool permissionResult = true;
  int permissionRequests = 0;

  @override
  Future<void> cancelNotificationById(int id) async {
    canceledIds.add(id);
  }

  @override
  Future<bool> requestNotificationPermission() async {
    permissionRequests++;
    return permissionResult;
  }

  @override
  Future<void> scheduleOneWeekBefore({
    required int id,
    required String title,
    required String body,
    required DateTime targetDate,
  }) async {
    scheduledExpiryIds.add(id);
  }

  @override
  Future<void> scheduleTwoWeeksBefore({
    required int id,
    required String title,
    required String body,
    required DateTime targetDate,
  }) async {
    scheduledExpiryIds.add(id);
  }

  @override
  Future<void> scheduleOneMonthBefore({
    required int id,
    required String title,
    required String body,
    required DateTime targetDate,
  }) async {
    scheduledExpiryIds.add(id);
  }
}

class _FakeRoutineReminderService extends RoutineReminderService {
  int rescheduleCount = 0;

  _FakeRoutineReminderService(super.notificationService);

  @override
  Future<void> reschedule({
    required ReminderSettings settings,
    required RoutinePlan plan,
    IrritationMode? irritationMode,
    DaySlotOverrides? todayOverride,
    DayRoutine? todayEffectiveRoutine,
    bool isMorningDoneToday = false,
    bool isNightDoneToday = false,
  }) async {
    rescheduleCount++;
  }
}

Map<String, dynamic> _initialStoreMap() {
  final originalProduct = SkinCareProduct(
    id: 11,
    name: 'Original Cleanser',
    type: ProductType.cleanser,
    useTime: UseTime.both,
    note: 'lukewarm water',
  );
  return <String, dynamic>{
    themeStorageKey: 'light',
    routineConfigStorageKey: jsonEncode(
      const RoutineConfig(
        retinolNightsPerWeek: 1,
        ahaNightsPerWeek: 1,
        maskNightsPerWeek: 1,
        bufferRetinol: true,
      ).toJson(),
    ),
    reminderSettingsStorageKey: jsonEncode(
      const ReminderSettings(
        morningEnabled: false,
        pausedDates: {'2026-11-01'},
      ).toJson(),
    ),
    dailyLogStorageKey: jsonEncode({
      '2026-11-02': const DailyLogRecord(
        amCheckedIds: {11},
        pmCheckedIds: {11},
        done: true,
      ).toJson(),
    }),
    dayOverridesStorageKey: jsonEncode(
      DayOverrideCodec.toJsonMap(const {
        '2026-12-01': DaySlotOverrides(night: SlotOverride.skipActive),
      }),
    ),
    irritationModeStorageKey: jsonEncode(
      IrritationMode(
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 5),
        severity: IrritationSeverity.mild,
        gentleRestart: true,
      ).toJson(),
    ),
    productsStorageKey: jsonEncode([originalProduct.toJson()]),
  };
}

BackupData _incomingBackup({IrritationMode? irritationMode}) {
  return BackupData(
    exportedAt: DateTime(2026, 12, 2, 10, 0),
    products: [
      SkinCareProduct(
        id: 22,
        name: 'Restored Serum',
        type: ProductType.serum,
        useTime: UseTime.am,
        expiryDate: DateTime(2027, 6, 1),
        expiryReminder: ExpiryReminder.oneWeekBefore,
        note: 'wait 2 min',
      ),
    ],
    dailyLogs: const {
      '2026-12-01': DailyLogRecord(
        amCheckedIds: {22},
        pmCheckedIds: {},
        done: true,
      ),
    },
    reminderSettings: const ReminderSettings(
      morningEnabled: true,
      pausedDates: {'2026-11-29'},
    ),
    themeMode: 'dark',
    routineConfig: const RoutineConfig(
      retinolNightsPerWeek: 3,
      ahaNightsPerWeek: 2,
      maskNightsPerWeek: 0,
      bufferRetinol: true,
    ),
    dayOverrides: const {
      '2026-12-02': DaySlotOverrides(
        morning: SlotOverride.skipSlot,
        night: SlotOverride.swapRest,
      ),
    },
    irritationMode: irritationMode ??
        IrritationMode(
          startDate: DateTime(2026, 12, 2),
          endDate: DateTime(2026, 12, 8),
          severity: IrritationSeverity.moderate,
          gentleRestart: true,
        ),
  );
}

void main() {
  group('BackupService.applyBackup atomic restore', () {
    for (final failOnWrite in [1, 3, 5, 6, 7]) {
      test('rolls back all keys when write #$failOnWrite throws', () async {
        final initialData = _initialStoreMap();
        final store = _FakeKeyValueStore(initialData);
        final notifications = _FakeNotificationService();
        final reminders = _FakeRoutineReminderService(notifications);

        final container = ProviderContainer(
          overrides: [
            sessionManagerProvider.overrideWithValue(
              SessionManager(store: store),
            ),
            notificationServiceProvider.overrideWithValue(notifications),
            routineReminderServiceProvider.overrideWithValue(reminders),
          ],
        );
        addTearDown(container.dispose);

        // Prime providers with original state.
        expect(container.read(themeModeProvider), ThemeMode.light);
        expect(container.read(skinCareProductProvider).single.id, 11);

        store.failOnWriteNumber = failOnWrite;
        final status = await container
            .read(backupServiceProvider)
            .applyBackup(
              _incomingBackup(),
              now: DateTime(2026, 12, 2),
            );

        expect(status, BackupRestoreStatus.failedRolledBack);

        // Storage must match the exact original snapshot.
        expect(store.data, equals(initialData));

        // Providers reloaded from rolled-back storage must match original data.
        expect(container.read(themeModeProvider), ThemeMode.light);
        expect(
          container.read(routineConfigProvider),
          const RoutineConfig(
            retinolNightsPerWeek: 1,
            ahaNightsPerWeek: 1,
            maskNightsPerWeek: 1,
            bufferRetinol: true,
          ),
        );
        expect(
          container.read(reminderSettingsProvider).pausedDates,
          {'2026-11-01'},
        );
        expect(
          container.read(dailyLogProvider).keys,
          {'2026-11-02'},
        );
        expect(
          container.read(dayOverridesProvider),
          const {
            '2026-12-01': DaySlotOverrides(night: SlotOverride.skipActive),
          },
        );
        expect(
          container.read(irritationModeProvider),
          IrritationMode(
            startDate: DateTime(2026, 12, 1),
            endDate: DateTime(2026, 12, 5),
            severity: IrritationSeverity.mild,
            gentleRestart: true,
          ),
        );
        expect(container.read(skinCareProductProvider).single.id, 11);
        expect(
          container.read(skinCareProductProvider).single.note,
          'lukewarm water',
        );

        // Side effects must not run when writes fail.
        expect(notifications.canceledIds, isEmpty);
        expect(notifications.scheduledExpiryIds, isEmpty);
        expect(notifications.permissionRequests, 0);
        expect(reminders.rescheduleCount, 0);
      });
    }

    test('rollback deletes keys that did not exist before restore', () async {
      final store = _FakeKeyValueStore(); // completely empty before restore
      final notifications = _FakeNotificationService();
      final reminders = _FakeRoutineReminderService(notifications);

      final container = ProviderContainer(
        overrides: [
          sessionManagerProvider.overrideWithValue(
            SessionManager(store: store),
          ),
          notificationServiceProvider.overrideWithValue(notifications),
          routineReminderServiceProvider.overrideWithValue(reminders),
        ],
      );
      addTearDown(container.dispose);

      store.failOnWriteNumber = 4;
      final status = await container
          .read(backupServiceProvider)
          .applyBackup(_incomingBackup(), now: DateTime(2026, 12, 2));

      expect(status, BackupRestoreStatus.failedRolledBack);
      expect(store.data, isEmpty);
      expect(container.read(skinCareProductProvider), isEmpty);
      expect(container.read(themeModeProvider), ThemeMode.system);
    });

    test('success path writes all keys, reloads providers, and reschedules',
        () async {
      final store = _FakeKeyValueStore(_initialStoreMap());
      final notifications = _FakeNotificationService()..permissionResult = true;
      final reminders = _FakeRoutineReminderService(notifications);

      final container = ProviderContainer(
        overrides: [
          sessionManagerProvider.overrideWithValue(
            SessionManager(store: store),
          ),
          notificationServiceProvider.overrideWithValue(notifications),
          routineReminderServiceProvider.overrideWithValue(reminders),
        ],
      );
      addTearDown(container.dispose);

      // Prime providers so previousProducts contains id 11.
      expect(container.read(skinCareProductProvider).single.id, 11);

      final status = await container
          .read(backupServiceProvider)
          .applyBackup(_incomingBackup(), now: DateTime(2026, 12, 2));

      expect(status, BackupRestoreStatus.success);
      expect(container.read(themeModeProvider), ThemeMode.dark);
      expect(
        container.read(routineConfigProvider),
        const RoutineConfig(
          retinolNightsPerWeek: 3,
          ahaNightsPerWeek: 2,
          maskNightsPerWeek: 0,
          bufferRetinol: true,
        ),
      );
      expect(
        container.read(reminderSettingsProvider).morningEnabled,
        isTrue,
      );
      expect(
        container.read(reminderSettingsProvider).pausedDates,
        {'2026-11-29'},
      );
      expect(container.read(dailyLogProvider).keys, {'2026-12-01'});
      expect(
        container.read(dayOverridesProvider),
        const {
          '2026-12-02': DaySlotOverrides(
            morning: SlotOverride.skipSlot,
            night: SlotOverride.swapRest,
          ),
        },
      );
      expect(
        container.read(irritationModeProvider),
        IrritationMode(
          startDate: DateTime(2026, 12, 2),
          endDate: DateTime(2026, 12, 8),
          severity: IrritationSeverity.moderate,
          gentleRestart: true,
        ),
      );
      expect(container.read(skinCareProductProvider).single.id, 22);
      expect(
        container.read(skinCareProductProvider).single.note,
        'wait 2 min',
      );

      expect(notifications.canceledIds, [11]);
      expect(notifications.scheduledExpiryIds, [22]);
      expect(reminders.rescheduleCount, 1);
      expect(notifications.permissionRequests, 1);
    });

    test('ignores restored irritationMode that has already ended', () async {
      final store = _FakeKeyValueStore(_initialStoreMap());
      final notifications = _FakeNotificationService()..permissionResult = true;
      final reminders = _FakeRoutineReminderService(notifications);

      final container = ProviderContainer(
        overrides: [
          sessionManagerProvider.overrideWithValue(
            SessionManager(store: store),
          ),
          notificationServiceProvider.overrideWithValue(notifications),
          routineReminderServiceProvider.overrideWithValue(reminders),
        ],
      );
      addTearDown(container.dispose);

      // Ended 2026-11-10 + 7d restart (2026-11-17) < 2026-12-02 -> ignored.
      final expiredMode = IrritationMode(
        startDate: DateTime(2026, 11, 5),
        endDate: DateTime(2026, 11, 10),
        severity: IrritationSeverity.mild,
        gentleRestart: true,
      );

      final status = await container.read(backupServiceProvider).applyBackup(
            _incomingBackup(irritationMode: expiredMode),
            now: DateTime(2026, 12, 2),
          );

      expect(status, BackupRestoreStatus.success);
      expect(store.data.containsKey(irritationModeStorageKey), isFalse);
      expect(container.read(irritationModeProvider), isNull);
    });
  });
}
