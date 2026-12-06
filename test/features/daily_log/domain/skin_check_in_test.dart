import 'dart:convert';

import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/backup/data/backup_service.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/history_calendar.dart';
import 'package:am_pm/features/daily_log/domain/history_csv_formatter.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/data/routine_reminder_service.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
  group('DailyLogRecord skinCheckIn JSON and validation', () {
    test('fixed tag set contains exactly the 6 allowed tags', () {
      expect(
        kSkinCheckInTags,
        const [
          'Calm',
          'Oily',
          'Dry',
          'Irritated',
          'Breakout',
          'Dull',
        ],
      );
    });

    test('missing, null, or empty skinCheckIn reads as empty and is omitted',
        () {
      final missing = DailyLogRecord.fromJson(const {
        'am': [1],
        'pm': [],
        'done': false,
      });
      expect(missing.skinCheckIn, isEmpty);
      expect(missing.toJson().containsKey('skinCheckIn'), isFalse);

      final explicitNull = DailyLogRecord.fromJson(const {
        'am': [],
        'pm': [],
        'done': false,
        'skinCheckIn': null,
      });
      expect(explicitNull.skinCheckIn, isEmpty);

      final explicitEmpty = DailyLogRecord.fromJson(const {
        'am': [],
        'pm': [],
        'done': false,
        'skinCheckIn': <String>[],
      });
      expect(explicitEmpty.skinCheckIn, isEmpty);
      expect(explicitEmpty.toJson().containsKey('skinCheckIn'), isFalse);
    });

    test('valid multi-select tags round-trip in canonical order', () {
      const rec = DailyLogRecord(
        skinCheckIn: {'Dull', 'Calm', 'Dry'},
      );
      final json = rec.toJson();
      expect(json['skinCheckIn'], ['Calm', 'Dry', 'Dull']);
      final decoded = DailyLogRecord.fromJson(json);
      expect(decoded.skinCheckIn, {'Calm', 'Dry', 'Dull'});
      expect(decoded.sortedSkinCheckIn, ['Calm', 'Dry', 'Dull']);
    });

    test('unknown tags and wrong types on local read are ignored safely', () {
      final mixed = DailyLogRecord.fromJson(const {
        'am': [],
        'pm': [],
        'done': false,
        'skinCheckIn': ['Calm', 'Glowing', 42, null, 'Oily', 'Calm'],
      });
      expect(mixed.skinCheckIn, {'Calm', 'Oily'});

      for (final bad in ['Calm', 123, true, {'Calm': true}]) {
        final rec = DailyLogRecord.fromJson({
          'am': const <int>[],
          'pm': const <int>[],
          'done': false,
          'skinCheckIn': bad,
        });
        expect(rec.skinCheckIn, isEmpty, reason: 'Expected empty for $bad');
      }
    });
  });

  group('DailyLogNotifier skinCheckIn with and without skipReason', () {
    final cleanser = SkinCareProduct(
      id: 1,
      name: 'Gentle Cleanser',
      type: ProductType.cleanser,
      useTime: UseTime.both,
    );
    final routine = DayRoutine(
      am: [RoutineStep(product: cleanser, type: ProductType.cleanser)],
      pm: [RoutineStep(product: cleanser, type: ProductType.cleanser)],
      pmLabel: 'Rest night',
    );
    final today = DateTime(2026, 12, 6);

    test('toggles multi-select tags, clears them, and rejects unknown tags',
        () async {
      final store = _FakeStore();
      final notifier = DailyLogNotifier(SessionManager(store: store));

      expect(
        await notifier.toggleSkinCheckInTag(date: today, tag: 'Glowing'),
        isFalse,
      );
      expect(notifier.state['2026-12-06'], isNull);

      expect(
        await notifier.toggleSkinCheckInTag(date: today, tag: 'Dry'),
        isTrue,
      );
      expect(
        await notifier.toggleSkinCheckInTag(date: today, tag: 'Calm'),
        isTrue,
      );
      expect(
        notifier.state['2026-12-06']?.sortedSkinCheckIn,
        ['Calm', 'Dry'],
      );
      expect(notifier.state['2026-12-06']?.done, isFalse);

      // Toggling one off keeps the other.
      expect(
        await notifier.toggleSkinCheckInTag(date: today, tag: 'Dry'),
        isTrue,
      );
      expect(notifier.state['2026-12-06']?.skinCheckIn, {'Calm'});

      // Clearing removes empty record cleanly.
      expect(await notifier.clearSkinCheckIn(date: today), isTrue);
      expect(notifier.state['2026-12-06'], isNull);
    });

    test('coexists with skipReason, step toggles, and widget markSlotDone',
        () async {
      final store = _FakeStore();
      final notifier = DailyLogNotifier(SessionManager(store: store));

      // Set skipReason + skinCheckIn on the same day.
      await notifier.setSkipReason(
        date: today,
        reason: 'Tired',
        isSkipped: true,
      );
      await notifier.toggleSkinCheckInTag(date: today, tag: 'Irritated');
      await notifier.toggleSkinCheckInTag(date: today, tag: 'Dry');

      final both = notifier.state['2026-12-06']!;
      expect(both.skipReason, 'Tired');
      expect(both.sortedSkinCheckIn, ['Dry', 'Irritated']);

      // Clearing skipReason (e.g. Undo skip) preserves skinCheckIn.
      await notifier.recomputeDoneForDate(
        date: today,
        effectiveRoutine: routine,
        pruneToEffective: true,
        clearSkipReason: true,
      );
      expect(notifier.state['2026-12-06']?.skipReason, isNull);
      expect(
        notifier.state['2026-12-06']?.sortedSkinCheckIn,
        ['Dry', 'Irritated'],
      );

      // Toggling a step preserves skinCheckIn.
      await notifier.toggleStep(
        date: today,
        isMorning: true,
        productId: 1,
        dayRoutine: routine,
      );
      expect(
        notifier.state['2026-12-06']?.sortedSkinCheckIn,
        ['Dry', 'Irritated'],
      );

      // Marking Night done via WidgetSummaryBuilder.markSlotDone preserves skinCheckIn.
      await notifier.markSlotDone(
        date: today,
        slot: WidgetSlot.night,
        dayRoutine: routine,
      );
      final afterDone = notifier.state['2026-12-06']!;
      expect(afterDone.done, isTrue);
      expect(afterDone.sortedSkinCheckIn, ['Dry', 'Irritated']);

      // Clearing check-in preserves done status and checked IDs.
      await notifier.clearSkinCheckIn(date: today);
      final afterClear = notifier.state['2026-12-06']!;
      expect(afterClear.done, isTrue);
      expect(afterClear.amCheckedIds, {1});
      expect(afterClear.pmCheckedIds, {1});
      expect(afterClear.skinCheckIn, isEmpty);
    });

    test('rolls back state when Hive write fails', () async {
      final store = _FakeStore();
      final notifier = DailyLogNotifier(SessionManager(store: store));
      store.failOnWriteNumber = 1;

      final ok = await notifier.toggleSkinCheckInTag(date: today, tag: 'Calm');
      expect(ok, isFalse);
      expect(notifier.state['2026-12-06'], isNull);
    });
  });

  group('skinCheckIn has no effect on streak, calendar status, widget, or reminders',
      () {
    test('check-in-only day stays neutral for streak, status, and CSV', () {
      final today = DateTime(2026, 12, 6);
      final logs = {
        '2026-12-06': const DailyLogRecord(skinCheckIn: {'Calm', 'Oily'}),
      };

      // Streak is 0 (check-in does not mark done).
      final doneDates = {
        for (final e in logs.entries)
          if (e.value.done) e.key,
      };
      expect(StreakCalculator.current(doneDates, today), 0);

      // Calendar day status stays empty (not partial or done), firstLoggedDate stays null,
      // while hasAnyHistory returns true so the user can view the check-in in History.
      expect(HistoryCalendarBuilder.firstLoggedDate(logs, today), isNull);
      expect(HistoryCalendarBuilder.hasAnyHistory(logs, today), isTrue);
      final month = HistoryCalendarBuilder.buildMonth(
        year: 2026,
        month: 12,
        logs: logs,
        pausedDates: const {},
        today: today,
      );
      final todayCell = month.days[5];
      expect(todayCell.status, HistoryDayStatus.empty);
      expect(todayCell.record?.sortedSkinCheckIn, ['Calm', 'Oily']);

      // CSV formatter emits header only when no checklist activity exists.
      expect(
        HistoryCsvFormatter.format(
          logs: logs,
          pausedDates: const {},
          today: today,
        ),
        'date,morning,night,status\n',
      );

      // Routine plan, widget summary, and reminder text are unaffected.
      final products = [
        SkinCareProduct(
          id: 1,
          name: 'Gentle Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
        ),
      ];
      final plan = RoutinePlanner.generate(products, today: today);
      final widgetWithout = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: const {},
        now: DateTime(2026, 12, 6, 9, 0),
      );
      final widgetWith = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: logs,
        now: DateTime(2026, 12, 6, 9, 0),
      );
      expect(widgetWith.stepNames, widgetWithout.stepNames);
      expect(widgetWith.isDone, widgetWithout.isDone);
      expect(widgetWith.streak, widgetWithout.streak);

      final msg = ReminderMessageBuilder.build(
        dayRoutine: plan.forDate(today),
        isMorning: true,
      )!;
      expect(msg.body, isNot(contains('Calm')));
      expect(msg.body, isNot(contains('Oily')));
    });
  });

  group('BackupCodec and BackupService skinCheckIn', () {
    BackupData sampleBackup({
      Set<String> checkIn = const {},
      String? skipReason,
    }) =>
        BackupData(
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
            '2026-12-06': DailyLogRecord(
              amCheckedIds: const {1},
              pmCheckedIds: const {},
              done: false,
              skipReason: skipReason,
              skinCheckIn: checkIn,
            ),
          },
          reminderSettings: const ReminderSettings(),
          themeMode: 'system',
        );

    test('round-trips skinCheckIn tags with and without skipReason', () {
      final backup = sampleBackup(
        checkIn: const {'Calm', 'Breakout', 'Dull'},
        skipReason: 'Tired',
      );
      final encoded = BackupCodec.encode(backup);
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      expect(rawMap['schemaVersion'], 1);

      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      final data = (decoded as BackupDecodeSuccess).data;
      expect(data, backup);
      expect(
        data.dailyLogs['2026-12-06']!.sortedSkinCheckIn,
        ['Calm', 'Breakout', 'Dull'],
      );
      expect(data.dailyLogs['2026-12-06']!.skipReason, 'Tired');

      // Explicit empty array [] is valid.
      (rawMap['data']['dailyLogs']['2026-12-06'] as Map)['skinCheckIn'] =
          <String>[];
      final decodedEmpty = BackupCodec.decode(jsonEncode(rawMap));
      expect(decodedEmpty, isA<BackupDecodeSuccess>());
      expect(
        (decodedEmpty as BackupDecodeSuccess)
            .data
            .dailyLogs['2026-12-06']!
            .skinCheckIn,
        isEmpty,
      );
    });

    test('old backup without skinCheckIn imports cleanly as empty', () {
      final encoded = BackupCodec.encode(sampleBackup());
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      final entry = rawMap['data']['dailyLogs']['2026-12-06'] as Map;
      expect(entry.containsKey('skinCheckIn'), isFalse);

      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      expect(
        (decoded as BackupDecodeSuccess)
            .data
            .dailyLogs['2026-12-06']!
            .skinCheckIn,
        isEmpty,
      );
    });

    test('invalid tag or wrong type rejects entire backup import', () {
      for (final bad in [
        'Calm',
        null,
        42,
        true,
        <String>['UnknownTag'],
        <dynamic>['Calm', 'Glowing'],
        <dynamic>['Calm', 1],
        <dynamic>[null],
      ]) {
        final rawMap = jsonDecode(BackupCodec.encode(sampleBackup()))
            as Map<String, dynamic>;
        (rawMap['data']['dailyLogs']['2026-12-06'] as Map)['skinCheckIn'] = bad;
        final result = BackupCodec.decode(jsonEncode(rawMap));
        expect(
          result,
          isA<BackupDecodeError>(),
          reason: 'Expected error for skinCheckIn=$bad',
        );
        expect(
          (result as BackupDecodeError).failure.type,
          BackupDecodeFailureType.invalidSection,
        );
      }
    });

    test('rollback restores original skinCheckIn on write failure', () async {
      final originalLogs = {
        '2026-12-06': const DailyLogRecord(
          skinCheckIn: {'Calm', 'Dry'},
        ).toJson(),
      };
      final initialData = <String, dynamic>{
        themeStorageKey: 'light',
        routineConfigStorageKey: jsonEncode(RoutineConfig.defaults.toJson()),
        reminderSettingsStorageKey:
            jsonEncode(const ReminderSettings().toJson()),
        dailyLogStorageKey: jsonEncode(originalLogs),
        dayOverridesStorageKey: jsonEncode(const <String, dynamic>{}),
        productsStorageKey: jsonEncode([
          SkinCareProduct(id: 1, name: 'Gentle Cleanser').toJson(),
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

      expect(
        container.read(dailyLogProvider)['2026-12-06']?.sortedSkinCheckIn,
        ['Calm', 'Dry'],
      );

      store.failOnWriteNumber = 6;
      final status = await container
          .read(backupServiceProvider)
          .applyBackup(sampleBackup(checkIn: const {'Oily'}));

      expect(status, BackupRestoreStatus.failedRolledBack);
      expect(store.data, equals(initialData));
      expect(
        container.read(dailyLogProvider)['2026-12-06']?.sortedSkinCheckIn,
        ['Calm', 'Dry'],
      );
    });
  });
}
