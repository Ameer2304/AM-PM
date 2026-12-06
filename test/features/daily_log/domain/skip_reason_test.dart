import 'dart:convert';

import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/backup/data/backup_service.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/history_calendar.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/data/routine_reminder_service.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class _FakeStore implements KeyValueStore {
  final Map<String, dynamic> data;
  int? failOnWriteNumber;
  int writeAttempts = 0;

  _FakeStore([Map<String, dynamic>? initial])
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
  @override
  Future<void> cancelNotificationById(int id) async {}

  @override
  Future<bool> requestNotificationPermission() async => true;
}

class _FakeRoutineReminderService extends RoutineReminderService {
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
  }) async {}
}

void main() {
  setUpAll(() {
    tz_data.initializeTimeZones();
  });

  group('DailyLogRecord skipReason JSON', () {
    test('fixed tag set contains exactly the 6 allowed reasons', () {
      expect(
        kSkipReasons,
        const [
          'Tired',
          'Irritated skin',
          'Travelling',
          'Out of product',
          'Forgot',
          'Other',
        ],
      );
    });

    test('missing or null skipReason reads as null and is omitted from toJson',
        () {
      final missing = DailyLogRecord.fromJson(const {
        'am': [1],
        'pm': [],
        'done': false,
      });
      expect(missing.skipReason, isNull);
      expect(missing.toJson().containsKey('skipReason'), isFalse);

      final explicitNull = DailyLogRecord.fromJson(const {
        'am': [],
        'pm': [],
        'done': false,
        'skipReason': null,
      });
      expect(explicitNull.skipReason, isNull);
    });

    test('valid reasons round-trip cleanly', () {
      for (final reason in kSkipReasons) {
        final rec = DailyLogRecord(skipReason: reason);
        final json = rec.toJson();
        expect(json['skipReason'], reason);
        expect(DailyLogRecord.fromJson(json).skipReason, reason);
      }
    });

    test('unknown or non-string stored tag reads as Other and never crashes',
        () {
      expect(
        DailyLogRecord.fromJson(const {
          'am': [],
          'pm': [],
          'done': false,
          'skipReason': 'Custom free text',
        }).skipReason,
        'Other',
      );
      expect(
        DailyLogRecord.fromJson(const {
          'am': [],
          'pm': [],
          'done': false,
          'skipReason': '',
        }).skipReason,
        'Other',
      );
      expect(
        DailyLogRecord.fromJson(const {
          'am': [],
          'pm': [],
          'done': false,
          'skipReason': 42,
        }).skipReason,
        'Other',
      );
    });
  });

  group('DailyLogNotifier skipReason rules', () {
    test('stores reason only when skipped and clears when unskipped', () async {
      final store = _FakeStore();
      final notifier = DailyLogNotifier(SessionManager(store: store));
      final today = DateTime(2026, 12, 6);
      const emptyRoutine = DayRoutine(am: [], pm: [], pmLabel: 'Rest night');

      // Refuses free text outside kSkipReasons.
      final bad = await notifier.setSkipReason(
        date: today,
        reason: 'Free text',
        isSkipped: true,
      );
      expect(bad, isFalse);
      expect(notifier.state['2026-12-06'], isNull);

      // Cannot set reason when slot is not skipped.
      await notifier.setSkipReason(
        date: today,
        reason: 'Tired',
        isSkipped: false,
      );
      expect(notifier.state['2026-12-06'], isNull);

      // Sets reason when slot is skipped.
      final ok = await notifier.setSkipReason(
        date: today,
        reason: 'Tired',
        isSkipped: true,
      );
      expect(ok, isTrue);
      expect(notifier.state['2026-12-06']?.skipReason, 'Tired');

      // Clearing skip clears the reason.
      final cleared = await notifier.recomputeDoneForDate(
        date: today,
        effectiveRoutine: emptyRoutine,
        pruneToEffective: true,
        clearSkipReason: true,
      );
      expect(cleared, isTrue);
      expect(notifier.state['2026-12-06'], isNull);
    });
  });

  group('History monthly skip summary and month boundary (Asia/Kuala_Lumpur)',
      () {
    test('formats neutral count matching canonical reason order', () {
      final summary = HistoryCalendarBuilder.monthlySkipSummary(
        year: 2026,
        month: 12,
        today: DateTime(2026, 12, 20),
        logs: const {
          '2026-12-01': DailyLogRecord(skipReason: 'Travelling'),
          '2026-12-03': DailyLogRecord(skipReason: 'Tired'),
          '2026-12-05': DailyLogRecord(skipReason: 'Travelling'),
          // Previous month ignored:
          '2026-11-30': DailyLogRecord(skipReason: 'Forgot'),
          // Future date ignored:
          '2026-12-25': DailyLogRecord(skipReason: 'Other'),
        },
        dayOverrides: const {
          '2026-12-01': DaySlotOverrides(night: SlotOverride.skipSlot),
          '2026-12-03': DaySlotOverrides(morning: SlotOverride.skipSlot),
          '2026-12-05': DaySlotOverrides(
            morning: SlotOverride.skipSlot,
            night: SlotOverride.skipSlot,
          ),
        },
      );

      expect(summary.totalSkips, 3);
      expect(summary.reasonCounts, {'Tired': 1, 'Travelling': 2});
      expect(
        summary.format(),
        'Skips this month: 3 - Tired 1, Travelling 2',
      );
    });

    test('counts skips without a reason and omits dash when none tagged', () {
      final summary = HistoryCalendarBuilder.monthlySkipSummary(
        year: 2026,
        month: 12,
        today: DateTime(2026, 12, 10),
        logs: const {},
        dayOverrides: const {
          '2026-12-02': DaySlotOverrides(night: SlotOverride.skipSlot),
          '2026-12-04': DaySlotOverrides(morning: SlotOverride.skipSlot),
        },
      );

      expect(summary.totalSkips, 2);
      expect(summary.reasonCounts, isEmpty);
      expect(summary.format(), 'Skips this month: 2');
    });

    test('respects Asia/Kuala_Lumpur month boundary when UTC is still previous month',
        () {
      // 2026-12-01 00:30 +08:00 == 2026-11-30 16:30 UTC
      final kl = tz.getLocation('Asia/Kuala_Lumpur');
      final klMidnightDec1 = tz.TZDateTime(kl, 2026, 12, 1, 0, 30);
      expect(klMidnightDec1.toUtc().month, 11);
      expect(klMidnightDec1.month, 12);
      expect(klMidnightDec1.day, 1);

      final logs = const {
        '2026-11-30': DailyLogRecord(skipReason: 'Tired'),
        '2026-12-01': DailyLogRecord(skipReason: 'Travelling'),
      };
      final overrides = const {
        '2026-11-30': DaySlotOverrides(night: SlotOverride.skipSlot),
        '2026-12-01': DaySlotOverrides(morning: SlotOverride.skipSlot),
      };

      final nov = HistoryCalendarBuilder.monthlySkipSummary(
        year: 2026,
        month: 11,
        logs: logs,
        dayOverrides: overrides,
        today: klMidnightDec1,
      );
      final dec = HistoryCalendarBuilder.monthlySkipSummary(
        year: 2026,
        month: 12,
        logs: logs,
        dayOverrides: overrides,
        today: klMidnightDec1,
      );

      expect(nov.totalSkips, 1);
      expect(nov.format(prefix: 'Skips in Nov 2026'),
          'Skips in Nov 2026: 1 - Tired 1');
      expect(dec.totalSkips, 1);
      expect(dec.format(), 'Skips this month: 1 - Travelling 1');
    });

    test('streak is identical with and without skip reasons', () {
      final today = DateTime(2026, 12, 6);
      final logsWithoutReason = const {
        '2026-12-03': DailyLogRecord(done: true),
        '2026-12-04': DailyLogRecord(done: true),
        '2026-12-05': DailyLogRecord(done: false),
        '2026-12-06': DailyLogRecord(done: true),
      };
      final logsWithReason = const {
        '2026-12-03': DailyLogRecord(done: true),
        '2026-12-04': DailyLogRecord(done: true),
        '2026-12-05': DailyLogRecord(done: false, skipReason: 'Tired'),
        '2026-12-06': DailyLogRecord(done: true),
      };
      final overrides = const {
        '2026-12-05': DaySlotOverrides(
          morning: SlotOverride.skipSlot,
          night: SlotOverride.skipSlot,
        ),
      };
      final skippedDates = DayOverrideCodec.fullySkippedDates(overrides);

      Set<String> doneOf(Map<String, DailyLogRecord> m) => {
            for (final e in m.entries)
              if (e.value.done) e.key,
          };

      expect(
        StreakCalculator.current(
          doneOf(logsWithReason),
          today,
          skippedDates: skippedDates,
        ),
        StreakCalculator.current(
          doneOf(logsWithoutReason),
          today,
          skippedDates: skippedDates,
        ),
      );
      expect(
        StreakCalculator.longestStreak(
          doneOf(logsWithReason),
          today,
          skippedDates: skippedDates,
        ),
        StreakCalculator.longestStreak(
          doneOf(logsWithoutReason),
          today,
          skippedDates: skippedDates,
        ),
      );
    });
  });

  group('BackupCodec and BackupService skipReason handling', () {
    BackupData sampleBackup({String? skipReason}) => BackupData(
          exportedAt: DateTime(2026, 12, 6, 10, 0),
          products: [
            SkinCareProduct(
              id: 1,
              name: 'Gentle Cleanser',
              type: ProductType.cleanser,
              useTime: UseTime.both,
            ),
          ],
          dailyLogs: {
            '2026-12-05': DailyLogRecord(
              amCheckedIds: const {},
              pmCheckedIds: const {},
              done: false,
              skipReason: skipReason,
            ),
          },
          reminderSettings: const ReminderSettings(),
          themeMode: 'system',
          dayOverrides: const {
            '2026-12-05': DaySlotOverrides(night: SlotOverride.skipSlot),
          },
        );

    test('round-trips valid skipReason and keeps schemaVersion 1', () {
      final original = sampleBackup(skipReason: 'Irritated skin');
      final encoded = BackupCodec.encode(original);
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      expect(rawMap['schemaVersion'], 1);

      final result = BackupCodec.decode(encoded);
      expect(result, isA<BackupDecodeSuccess>());
      final decoded = (result as BackupDecodeSuccess).data;
      expect(decoded, original);
      expect(decoded.dailyLogs['2026-12-05']?.skipReason, 'Irritated skin');
    });

    test('old backup without skipReason imports cleanly with null', () {
      final encoded = BackupCodec.encode(sampleBackup());
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      final logEntry = (rawMap['data']['dailyLogs'] as Map)['2026-12-05'] as Map;
      expect(logEntry.containsKey('skipReason'), isFalse);

      final result = BackupCodec.decode(encoded);
      expect(result, isA<BackupDecodeSuccess>());
      expect(
        (result as BackupDecodeSuccess).data.dailyLogs['2026-12-05']?.skipReason,
        isNull,
      );
    });

    test('rejects entire backup on invalid skipReason value', () {
      for (final badValue in ['Sick', '', 123, null, true]) {
        final rawMap =
            jsonDecode(BackupCodec.encode(sampleBackup())) as Map<String, dynamic>;
        (rawMap['data']['dailyLogs']['2026-12-05'] as Map)['skipReason'] =
            badValue;
        final result = BackupCodec.decode(jsonEncode(rawMap));
        expect(result, isA<BackupDecodeError>(),
            reason: 'Expected error for skipReason=$badValue');
        expect(
          (result as BackupDecodeError).failure.type,
          BackupDecodeFailureType.invalidSection,
        );
      }
    });

    test('rollback restores original dailyLogs including skipReason on write failure',
        () async {
      final initialData = <String, dynamic>{
        themeStorageKey: 'light',
        routineConfigStorageKey: jsonEncode(RoutineConfig.defaults.toJson()),
        reminderSettingsStorageKey:
            jsonEncode(const ReminderSettings().toJson()),
        dailyLogStorageKey: jsonEncode({
          '2026-12-05': const DailyLogRecord(
            skipReason: 'Tired',
          ).toJson(),
        }),
        dayOverridesStorageKey: jsonEncode(
          DayOverrideCodec.toJsonMap(const {
            '2026-12-05': DaySlotOverrides(night: SlotOverride.skipSlot),
          }),
        ),
        productsStorageKey: jsonEncode([
          SkinCareProduct(id: 1, name: 'Cleanser').toJson(),
        ]),
      };

      final store = _FakeStore(initialData);
      final notifications = _FakeNotificationService();
      final container = ProviderContainer(
        overrides: [
          sessionManagerProvider.overrideWithValue(SessionManager(store: store)),
          notificationServiceProvider.overrideWithValue(notifications),
          routineReminderServiceProvider
              .overrideWithValue(_FakeRoutineReminderService(notifications)),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(dailyLogProvider)['2026-12-05']?.skipReason, 'Tired');

      // Fail on products write (after dailyLogs has been overwritten).
      store.failOnWriteNumber = 6;
      final status = await container
          .read(backupServiceProvider)
          .applyBackup(sampleBackup(skipReason: 'Travelling'));

      expect(status, BackupRestoreStatus.failedRolledBack);
      expect(store.data, equals(initialData));
      expect(container.read(dailyLogProvider)['2026-12-05']?.skipReason, 'Tired');
    });
  });
}
