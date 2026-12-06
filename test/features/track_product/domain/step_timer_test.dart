import 'dart:convert';

import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/backup/data/backup_service.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/daily_log/domain/step_timer.dart';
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
  group('SkinCareProduct waitMinutes JSON and validation', () {
    Map<String, dynamic> baseJson({
      dynamic waitMinutes,
      bool includeWait = false,
      String? note,
    }) =>
        {
          'id': 10,
          'name': 'AHA Toner',
          'type': 'toner',
          'useTime': 'pm',
          'actives': ['aha'],
          if (note != null) 'note': note,
          if (includeWait) 'waitMinutes': waitMinutes,
        };

    test('missing or zero waitMinutes reads as 0 and is omitted from toJson',
        () {
      final missing = SkinCareProduct.fromJson(baseJson());
      expect(missing.waitMinutes, 0);
      expect(missing.toJson().containsKey('waitMinutes'), isFalse);

      final zero = SkinCareProduct.fromJson(
        baseJson(includeWait: true, waitMinutes: 0),
      );
      expect(zero.waitMinutes, 0);
      expect(zero.toJson().containsKey('waitMinutes'), isFalse);
    });

    test('existing 80-char note text is never parsed into waitMinutes', () {
      final product = SkinCareProduct.fromJson(
        baseJson(note: 'wait 5 min before moisturizer'),
      );
      expect(product.note, 'wait 5 min before moisturizer');
      expect(product.waitMinutes, 0);
    });

    test('valid waitMinutes 1..10 round-trip through toJson and fromJson', () {
      for (var m = 1; m <= 10; m++) {
        final product = SkinCareProduct(id: m, name: 'P$m', waitMinutes: m);
        final json = product.toJson();
        expect(json['waitMinutes'], m);
        expect(SkinCareProduct.fromJson(json).waitMinutes, m);
      }
    });

    test('out-of-range or non-int waitMinutes on local read reads as 0', () {
      for (final bad in [-1, 11, 99, 2.5, '3', true, null, <int>[]]) {
        final product = SkinCareProduct.fromJson(
          baseJson(includeWait: true, waitMinutes: bad),
        );
        expect(product.waitMinutes, 0, reason: 'Expected 0 for $bad');
      }
    });

    test('constructor rejects out-of-range waitMinutes and copyWith updates',
        () {
      expect(
        () => SkinCareProduct(id: 1, name: 'P', waitMinutes: -1),
        throwsArgumentError,
      );
      expect(
        () => SkinCareProduct(id: 1, name: 'P', waitMinutes: 11),
        throwsArgumentError,
      );

      final p = SkinCareProduct(id: 1, name: 'P', waitMinutes: 3);
      expect(p.copyWith(waitMinutes: 10).waitMinutes, 10);
      expect(p.copyWith(waitMinutes: 0).waitMinutes, 0);
    });
  });

  group('StepTimerController fake async countdown', () {
    test('formats mm:ss cleanly', () {
      expect(StepTimerController.formatDuration(-5), '00:00');
      expect(StepTimerController.formatDuration(0), '00:00');
      expect(StepTimerController.formatDuration(5), '00:05');
      expect(StepTimerController.formatDuration(60), '01:00');
      expect(StepTimerController.formatDuration(125), '02:05');
      expect(StepTimerController.formatDuration(600), '10:00');
    });

    testWidgets('start counts down each second and vibrates once on finish',
        (tester) async {
      var changes = 0;
      var vibrations = 0;
      final controller = StepTimerController(
        onChanged: () => changes++,
        onFinish: () => vibrations++,
      );
      addTearDown(controller.dispose);

      controller.start('night:2:1', minutes: 1);
      expect(controller.isRunning, isTrue);
      expect(controller.isRunningFor('night:2:1'), isTrue);
      expect(controller.remainingSeconds, 60);
      expect(changes, 1);

      await tester.pump(const Duration(seconds: 1));
      expect(controller.remainingSeconds, 59);
      expect(vibrations, 0);

      await tester.pump(const Duration(seconds: 58));
      expect(controller.remainingSeconds, 1);
      expect(controller.isRunning, isTrue);
      expect(vibrations, 0);

      await tester.pump(const Duration(seconds: 1));
      expect(controller.isRunning, isFalse);
      expect(controller.activeKey, isNull);
      expect(controller.remainingSeconds, 0);
      expect(vibrations, 1);

      // No extra ticks or vibrations after completion.
      await tester.pump(const Duration(seconds: 10));
      expect(vibrations, 1);
    });

    testWidgets('cancel stops countdown without vibrating', (tester) async {
      var vibrations = 0;
      final controller = StepTimerController(
        onFinish: () => vibrations++,
      );
      addTearDown(controller.dispose);

      controller.start('night:2:1', minutes: 2);
      await tester.pump(const Duration(seconds: 30));
      expect(controller.remainingSeconds, 90);

      controller.cancel();
      expect(controller.isRunning, isFalse);
      expect(controller.activeKey, isNull);
      expect(controller.remainingSeconds, 0);

      await tester.pump(const Duration(minutes: 5));
      expect(vibrations, 0);
    });

    testWidgets(
        'runs only one timer at a time and replaces active timer cleanly',
        (tester) async {
      var vibrations = 0;
      final controller = StepTimerController(
        onFinish: () => vibrations++,
      );
      addTearDown(controller.dispose);

      controller.start('night:2:1', minutes: 1);
      await tester.pump(const Duration(seconds: 40));
      expect(controller.remainingSeconds, 20);

      // Starting a second timer cancels the first without vibrating.
      controller.start('night:3:2', minutes: 2);
      expect(controller.isRunningFor('night:2:1'), isFalse);
      expect(controller.isRunningFor('night:3:2'), isTrue);
      expect(controller.remainingSeconds, 120);

      // Passing the first timer's remaining 20s must not fire finish.
      await tester.pump(const Duration(seconds: 30));
      expect(vibrations, 0);
      expect(controller.remainingSeconds, 90);

      // Finishing the second timer vibrates once.
      await tester.pump(const Duration(seconds: 90));
      expect(controller.isRunning, isFalse);
      expect(vibrations, 1);
    });

    testWidgets('dispose stops timer cleanly without calling onFinish',
        (tester) async {
      var vibrations = 0;
      final controller = StepTimerController(
        onFinish: () => vibrations++,
      );
      controller.start('morning:1:0', minutes: 1);
      controller.dispose();
      await tester.pump(const Duration(minutes: 2));
      expect(vibrations, 0);
    });
  });

  group('waitMinutes does not alter plan order, widget text, or reminder text',
      () {
    final plainShelf = [
      SkinCareProduct(
        id: 1,
        name: 'Gentle Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.both,
      ),
      SkinCareProduct(
        id: 2,
        name: 'AHA Toner',
        type: ProductType.toner,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.aha},
      ),
      SkinCareProduct(
        id: 3,
        name: 'Barrier Moisturizer',
        type: ProductType.moisturizer,
        useTime: UseTime.both,
      ),
      SkinCareProduct(
        id: 4,
        name: 'Daily Sunscreen',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
      ),
    ];

    final timedShelf = [
      plainShelf[0].copyWith(waitMinutes: 1),
      plainShelf[1].copyWith(waitMinutes: 5),
      plainShelf[2].copyWith(waitMinutes: 2),
      plainShelf[3].copyWith(waitMinutes: 10),
    ];

    test('order, widget summary, and reminder text stay identical', () {
      final wednesday = DateTime(2026, 12, 9, 20, 0);
      final plainPlan = RoutinePlanner.generate(plainShelf, today: wednesday);
      final timedPlan = RoutinePlanner.generate(timedShelf, today: wednesday);

      for (var day = 1; day <= 7; day++) {
        expect(
          timedPlan.days[day]!.am.map((s) => s.product.id).toList(),
          plainPlan.days[day]!.am.map((s) => s.product.id).toList(),
        );
        expect(
          timedPlan.days[day]!.pm.map((s) => s.product.id).toList(),
          plainPlan.days[day]!.pm.map((s) => s.product.id).toList(),
        );
        expect(timedPlan.days[day]!.pmLabel, plainPlan.days[day]!.pmLabel);
      }

      final plainWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: plainPlan,
        logs: const {},
        now: wednesday,
      );
      final timedWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: timedPlan,
        logs: const {},
        now: wednesday,
      );
      expect(timedWidget.stepCount, plainWidget.stepCount);
      expect(timedWidget.stepNames, plainWidget.stepNames);
      expect(timedWidget.nightLabel, plainWidget.nightLabel);

      final plainAm = ReminderMessageBuilder.build(
        dayRoutine: plainPlan.forDate(wednesday),
        isMorning: true,
      )!;
      final timedAm = ReminderMessageBuilder.build(
        dayRoutine: timedPlan.forDate(wednesday),
        isMorning: true,
      )!;
      final plainPm = ReminderMessageBuilder.build(
        dayRoutine: plainPlan.forDate(wednesday),
        isMorning: false,
      )!;
      final timedPm = ReminderMessageBuilder.build(
        dayRoutine: timedPlan.forDate(wednesday),
        isMorning: false,
      )!;
      expect(timedAm.title, plainAm.title);
      expect(timedAm.body, plainAm.body);
      expect(timedPm.title, plainPm.title);
      expect(timedPm.body, plainPm.body);
      expect(timedPm.body, isNot(contains('min')));
    });
  });

  group('BackupCodec and BackupService waitMinutes', () {
    BackupData sampleBackup({int waitMinutes = 0}) => BackupData(
          exportedAt: DateTime(2026, 12, 6, 10, 0),
          products: [
            SkinCareProduct(
              id: 1,
              name: 'AHA Toner',
              type: ProductType.toner,
              useTime: UseTime.pm,
              actives: {ActiveIngredient.aha},
              waitMinutes: waitMinutes,
            ),
          ],
          dailyLogs: const {},
          reminderSettings: const ReminderSettings(),
          themeMode: 'system',
        );

    test('round-trips valid waitMinutes 0..10 and keeps schemaVersion 1', () {
      for (var m = 0; m <= 10; m++) {
        final backup = sampleBackup(waitMinutes: m);
        final encoded = BackupCodec.encode(backup);
        final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
        expect(rawMap['schemaVersion'], 1);

        final decoded = BackupCodec.decode(encoded);
        expect(decoded, isA<BackupDecodeSuccess>());
        final data = (decoded as BackupDecodeSuccess).data;
        expect(data, backup);
        expect(data.products.single.waitMinutes, m);
      }

      // Explicit waitMinutes: 0 in backup JSON is also accepted.
      final rawMap = jsonDecode(BackupCodec.encode(sampleBackup()))
          as Map<String, dynamic>;
      ((rawMap['data']['products'] as List).single as Map)['waitMinutes'] = 0;
      final decodedZero = BackupCodec.decode(jsonEncode(rawMap));
      expect(decodedZero, isA<BackupDecodeSuccess>());
      expect(
        (decodedZero as BackupDecodeSuccess).data.products.single.waitMinutes,
        0,
      );
    });

    test('old backup without waitMinutes imports as 0', () {
      final encoded = BackupCodec.encode(sampleBackup());
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      final firstProduct = (rawMap['data']['products'] as List).single as Map;
      expect(firstProduct.containsKey('waitMinutes'), isFalse);

      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      expect(
        (decoded as BackupDecodeSuccess).data.products.single.waitMinutes,
        0,
      );
    });

    test('invalid waitMinutes rejects entire backup import', () {
      for (final bad in [-1, 11, 1.5, '5', null, true]) {
        final rawMap = jsonDecode(BackupCodec.encode(sampleBackup()))
            as Map<String, dynamic>;
        ((rawMap['data']['products'] as List).single as Map)['waitMinutes'] =
            bad;
        final result = BackupCodec.decode(jsonEncode(rawMap));
        expect(
          result,
          isA<BackupDecodeError>(),
          reason: 'Expected error for waitMinutes=$bad',
        );
        expect(
          (result as BackupDecodeError).failure.type,
          BackupDecodeFailureType.invalidProduct,
        );
      }
    });

    test('rollback restores original waitMinutes on write failure', () async {
      final originalProduct = SkinCareProduct(
        id: 1,
        name: 'AHA Toner',
        waitMinutes: 5,
      );
      final initialData = <String, dynamic>{
        themeStorageKey: 'light',
        routineConfigStorageKey: jsonEncode(RoutineConfig.defaults.toJson()),
        reminderSettingsStorageKey:
            jsonEncode(const ReminderSettings().toJson()),
        dailyLogStorageKey: jsonEncode(const <String, dynamic>{}),
        dayOverridesStorageKey: jsonEncode(const <String, dynamic>{}),
        productsStorageKey: jsonEncode([originalProduct.toJson()]),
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

      expect(container.read(skinCareProductProvider).single.waitMinutes, 5);

      store.failOnWriteNumber = 6;
      final status = await container
          .read(backupServiceProvider)
          .applyBackup(sampleBackup(waitMinutes: 2));

      expect(status, BackupRestoreStatus.failedRolledBack);
      expect(store.data, equals(initialData));
      expect(container.read(skinCareProductProvider).single.waitMinutes, 5);
    });
  });
}
