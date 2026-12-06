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
  group('SkinCareProduct status JSON and validation', () {
    Map<String, dynamic> baseJson({
      dynamic status,
      bool includeStatus = false,
    }) =>
        {
          'id': 10,
          'name': 'Gentle Cleanser',
          'type': 'cleanser',
          'useTime': 'both',
          'actives': <String>[],
          if (includeStatus) 'status': status,
        };

    test('missing or Active status reads as Active and is omitted from toJson',
        () {
      final missing = SkinCareProduct.fromJson(baseJson());
      expect(missing.status, ProductStatus.active);
      expect(missing.toJson().containsKey('status'), isFalse);

      final explicitActive = SkinCareProduct.fromJson(
        baseJson(includeStatus: true, status: 'Active'),
      );
      expect(explicitActive.status, ProductStatus.active);
      expect(explicitActive.toJson().containsKey('status'), isFalse);
    });

    test('Finished and Paused round-trip cleanly and copyWith updates status',
        () {
      for (final status in [ProductStatus.finished, ProductStatus.paused]) {
        final p = SkinCareProduct(id: 1, name: 'Serum', status: status);
        final json = p.toJson();
        expect(json['status'], status.label);
        expect(SkinCareProduct.fromJson(json).status, status);
      }

      final active = SkinCareProduct(id: 1, name: 'Serum');
      expect(active.copyWith(status: ProductStatus.finished).status,
          ProductStatus.finished);
      expect(
        active
            .copyWith(status: ProductStatus.paused)
            .copyWith(status: ProductStatus.active)
            .status,
        ProductStatus.active,
      );
    });

    test('unknown or invalid local status defaults to Active (Wishlist excluded)',
        () {
      expect(
        ProductStatus.values.map((s) => s.label).toList(),
        ['Active', 'Finished', 'Paused'],
      );
      for (final bad in [
        'Wishlist',
        'Empty',
        'Archived',
        'active',
        '',
        null,
        1,
        true,
        <String>[],
      ]) {
        final product = SkinCareProduct.fromJson(
          baseJson(includeStatus: true, status: bad),
        );
        expect(
          product.status,
          ProductStatus.active,
          reason: 'Expected Active for $bad',
        );
      }
    });
  });

  group('status does not change routine order, widget, or reminders', () {
    final activeShelf = [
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

    final mixedStatusShelf = [
      activeShelf[0].copyWith(status: ProductStatus.finished),
      activeShelf[1].copyWith(status: ProductStatus.paused),
      activeShelf[2].copyWith(status: ProductStatus.finished),
      activeShelf[3].copyWith(status: ProductStatus.paused),
    ];

    test('order, widget summary, and reminder text stay identical', () {
      final monday = DateTime(2026, 12, 7, 20, 0);
      final activePlan = RoutinePlanner.generate(activeShelf, today: monday);
      final mixedPlan = RoutinePlanner.generate(mixedStatusShelf, today: monday);

      for (var day = 1; day <= 7; day++) {
        expect(
          mixedPlan.days[day]!.am.map((s) => s.product.id).toList(),
          activePlan.days[day]!.am.map((s) => s.product.id).toList(),
        );
        expect(
          mixedPlan.days[day]!.pm.map((s) => s.product.id).toList(),
          activePlan.days[day]!.pm.map((s) => s.product.id).toList(),
        );
        expect(mixedPlan.days[day]!.pmLabel, activePlan.days[day]!.pmLabel);
      }

      final activeWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: activePlan,
        logs: const {},
        now: monday,
      );
      final mixedWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: mixedPlan,
        logs: const {},
        now: monday,
      );
      expect(mixedWidget.stepCount, activeWidget.stepCount);
      expect(mixedWidget.stepNames, activeWidget.stepNames);
      expect(mixedWidget.nightLabel, activeWidget.nightLabel);

      final activeAm = ReminderMessageBuilder.build(
        dayRoutine: activePlan.forDate(monday),
        isMorning: true,
      )!;
      final mixedAm = ReminderMessageBuilder.build(
        dayRoutine: mixedPlan.forDate(monday),
        isMorning: true,
      )!;
      final activePm = ReminderMessageBuilder.build(
        dayRoutine: activePlan.forDate(monday),
        isMorning: false,
      )!;
      final mixedPm = ReminderMessageBuilder.build(
        dayRoutine: mixedPlan.forDate(monday),
        isMorning: false,
      )!;
      expect(mixedAm.title, activeAm.title);
      expect(mixedAm.body, activeAm.body);
      expect(mixedPm.title, activePm.title);
      expect(mixedPm.body, activePm.body);
      expect(mixedPm.body, isNot(contains('Finished')));
      expect(mixedPm.body, isNot(contains('Paused')));
    });
  });

  group('BackupCodec and BackupService product status', () {
    BackupData sampleBackup({ProductStatus status = ProductStatus.active}) =>
        BackupData(
          exportedAt: DateTime(2026, 12, 7, 10, 0),
          products: [
            SkinCareProduct(
              id: 1,
              name: 'Daily Serum',
              type: ProductType.serum,
              useTime: UseTime.both,
              status: status,
            ),
          ],
          dailyLogs: const {},
          reminderSettings: const ReminderSettings(),
          themeMode: 'system',
        );

    test('round-trips Finished, Paused, and explicit Active in schemaVersion 1',
        () {
      for (final status in [ProductStatus.finished, ProductStatus.paused]) {
        final backup = sampleBackup(status: status);
        final encoded = BackupCodec.encode(backup);
        final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
        expect(rawMap['schemaVersion'], 1);

        final decoded = BackupCodec.decode(encoded);
        expect(decoded, isA<BackupDecodeSuccess>());
        final data = (decoded as BackupDecodeSuccess).data;
        expect(data, backup);
        expect(data.products.single.status, status);
      }

      // Explicit "Active" is valid in backup JSON.
      final rawMap = jsonDecode(BackupCodec.encode(sampleBackup()))
          as Map<String, dynamic>;
      ((rawMap['data']['products'] as List).single as Map)['status'] = 'Active';
      final decodedActive = BackupCodec.decode(jsonEncode(rawMap));
      expect(decodedActive, isA<BackupDecodeSuccess>());
      expect(
        (decodedActive as BackupDecodeSuccess).data.products.single.status,
        ProductStatus.active,
      );
    });

    test('old backup without status imports as Active', () {
      final encoded = BackupCodec.encode(sampleBackup());
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      final firstProduct = (rawMap['data']['products'] as List).single as Map;
      expect(firstProduct.containsKey('status'), isFalse);

      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      expect(
        (decoded as BackupDecodeSuccess).data.products.single.status,
        ProductStatus.active,
      );
    });

    test('invalid status rejects entire backup import', () {
      for (final bad in [
        'Wishlist',
        'active',
        'Empty',
        '',
        null,
        1,
        false,
        <String>[],
      ]) {
        final rawMap = jsonDecode(BackupCodec.encode(sampleBackup()))
            as Map<String, dynamic>;
        ((rawMap['data']['products'] as List).single as Map)['status'] = bad;
        final result = BackupCodec.decode(jsonEncode(rawMap));
        expect(
          result,
          isA<BackupDecodeError>(),
          reason: 'Expected error for status=$bad',
        );
        expect(
          (result as BackupDecodeError).failure.type,
          BackupDecodeFailureType.invalidProduct,
        );
      }
    });

    test('rollback restores original status on write failure', () async {
      final originalProduct = SkinCareProduct(
        id: 1,
        name: 'Daily Serum',
        status: ProductStatus.paused,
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

      expect(
        container.read(skinCareProductProvider).single.status,
        ProductStatus.paused,
      );

      store.failOnWriteNumber = 6;
      final status = await container
          .read(backupServiceProvider)
          .applyBackup(sampleBackup(status: ProductStatus.finished));

      expect(status, BackupRestoreStatus.failedRolledBack);
      expect(store.data, equals(initialData));
      expect(
        container.read(skinCareProductProvider).single.status,
        ProductStatus.paused,
      );
    });
  });
}
