import 'dart:convert';

import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/backup/data/backup_service.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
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
  group('SkinCareProduct testing JSON and validation', () {
    Map<String, dynamic> baseJson({
      dynamic testing,
      bool includeTesting = false,
    }) =>
        {
          'id': 10,
          'name': 'Gentle Serum',
          'type': 'serum',
          'useTime': 'both',
          'actives': <String>[],
          if (includeTesting) 'testing': testing,
        };

    test('missing or false testing reads as false and is omitted from toJson',
        () {
      final missing = SkinCareProduct.fromJson(baseJson());
      expect(missing.testing, isFalse);
      expect(missing.toJson().containsKey('testing'), isFalse);

      final explicitFalse = SkinCareProduct.fromJson(
        baseJson(includeTesting: true, testing: false),
      );
      expect(explicitFalse.testing, isFalse);
      expect(explicitFalse.toJson().containsKey('testing'), isFalse);
    });

    test('testing true round-trips cleanly and copyWith toggles it', () {
      final p = SkinCareProduct(id: 1, name: 'New Serum', testing: true);
      final json = p.toJson();
      expect(json['testing'], isTrue);
      expect(SkinCareProduct.fromJson(json).testing, isTrue);

      expect(p.copyWith(testing: false).testing, isFalse);
      expect(p.copyWith(testing: false).copyWith(testing: true).testing, isTrue);
    });

    test('non-bool testing on local read defaults to false', () {
      for (final bad in ['true', 'false', 1, 0, null, <String>[]]) {
        final product = SkinCareProduct.fromJson(
          baseJson(includeTesting: true, testing: bad),
        );
        expect(product.testing, isFalse, reason: 'Expected false for $bad');
      }
    });
  });

  group('testing flag does not change routine order, widget, or reminders', () {
    final normalShelf = [
      SkinCareProduct(
        id: 1,
        name: 'Gentle Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.both,
      ),
      SkinCareProduct(
        id: 2,
        name: 'Retinol Serum',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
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

    final testingShelf = [
      normalShelf[0].copyWith(testing: true),
      normalShelf[1].copyWith(testing: true),
      normalShelf[2].copyWith(testing: true),
      normalShelf[3].copyWith(testing: true),
    ];

    test('order, widget summary, and reminder text stay identical', () {
      final monday = DateTime(2026, 12, 7, 20, 0);
      final normalPlan = RoutinePlanner.generate(normalShelf, today: monday);
      final testingPlan = RoutinePlanner.generate(testingShelf, today: monday);

      for (var day = 1; day <= 7; day++) {
        expect(
          testingPlan.days[day]!.am.map((s) => s.product.id).toList(),
          normalPlan.days[day]!.am.map((s) => s.product.id).toList(),
        );
        expect(
          testingPlan.days[day]!.pm.map((s) => s.product.id).toList(),
          normalPlan.days[day]!.pm.map((s) => s.product.id).toList(),
        );
        expect(testingPlan.days[day]!.pmLabel, normalPlan.days[day]!.pmLabel);
      }

      final normalWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: normalPlan,
        logs: const {},
        now: monday,
      );
      final testingWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: testingPlan,
        logs: const {},
        now: monday,
      );
      expect(testingWidget.stepCount, normalWidget.stepCount);
      expect(testingWidget.stepNames, normalWidget.stepNames);
      expect(testingWidget.nightLabel, normalWidget.nightLabel);

      final normalAm = ReminderMessageBuilder.build(
        dayRoutine: normalPlan.forDate(monday),
        isMorning: true,
      )!;
      final testingAm = ReminderMessageBuilder.build(
        dayRoutine: testingPlan.forDate(monday),
        isMorning: true,
      )!;
      final normalPm = ReminderMessageBuilder.build(
        dayRoutine: normalPlan.forDate(monday),
        isMorning: false,
      )!;
      final testingPm = ReminderMessageBuilder.build(
        dayRoutine: testingPlan.forDate(monday),
        isMorning: false,
      )!;
      expect(testingAm.title, normalAm.title);
      expect(testingAm.body, normalAm.body);
      expect(testingPm.title, normalPm.title);
      expect(testingPm.body, normalPm.body);
      expect(testingPm.body, isNot(contains('Testing')));
    });
  });

  group('BackupCodec and BackupService product testing flag', () {
    BackupData sampleBackup({bool testing = false}) => BackupData(
          exportedAt: DateTime(2026, 12, 6, 10, 0),
          products: [
            SkinCareProduct(
              id: 1,
              name: 'New Serum',
              type: ProductType.serum,
              useTime: UseTime.both,
              testing: testing,
            ),
          ],
          dailyLogs: const {},
          reminderSettings: const ReminderSettings(),
          themeMode: 'system',
        );

    test('round-trips testing true and explicit false, keeping schemaVersion 1',
        () {
      final backupTrue = sampleBackup(testing: true);
      final encoded = BackupCodec.encode(backupTrue);
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      expect(rawMap['schemaVersion'], 1);

      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      final data = (decoded as BackupDecodeSuccess).data;
      expect(data, backupTrue);
      expect(data.products.single.testing, isTrue);

      // Explicit testing: false is valid in backup JSON.
      ((rawMap['data']['products'] as List).single as Map)['testing'] = false;
      final decodedFalse = BackupCodec.decode(jsonEncode(rawMap));
      expect(decodedFalse, isA<BackupDecodeSuccess>());
      expect(
        (decodedFalse as BackupDecodeSuccess).data.products.single.testing,
        isFalse,
      );
    });

    test('old backup without testing imports as false', () {
      final encoded = BackupCodec.encode(sampleBackup());
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      final firstProduct = (rawMap['data']['products'] as List).single as Map;
      expect(firstProduct.containsKey('testing'), isFalse);

      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      expect(
        (decoded as BackupDecodeSuccess).data.products.single.testing,
        isFalse,
      );
    });

    test('non-bool testing rejects entire backup import', () {
      for (final bad in ['true', 1, 0, null, <String>[]]) {
        final rawMap = jsonDecode(BackupCodec.encode(sampleBackup()))
            as Map<String, dynamic>;
        ((rawMap['data']['products'] as List).single as Map)['testing'] = bad;
        final result = BackupCodec.decode(jsonEncode(rawMap));
        expect(
          result,
          isA<BackupDecodeError>(),
          reason: 'Expected error for testing=$bad',
        );
        expect(
          (result as BackupDecodeError).failure.type,
          BackupDecodeFailureType.invalidProduct,
        );
      }
    });

    test('rollback restores original testing flag on write failure', () async {
      final originalProduct = SkinCareProduct(
        id: 1,
        name: 'New Serum',
        testing: true,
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

      expect(container.read(skinCareProductProvider).single.testing, isTrue);

      store.failOnWriteNumber = 6;
      final status = await container
          .read(backupServiceProvider)
          .applyBackup(sampleBackup(testing: false));

      expect(status, BackupRestoreStatus.failedRolledBack);
      expect(store.data, equals(initialData));
      expect(container.read(skinCareProductProvider).single.testing, isTrue);
    });
  });
}
