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
  group('SkinCareProduct rating JSON and validation', () {
    Map<String, dynamic> baseJson({dynamic rating, bool includeRating = false}) =>
        {
          'id': 10,
          'name': 'Gentle Cleanser',
          'type': 'cleanser',
          'useTime': 'both',
          'actives': <String>[],
          if (includeRating) 'rating': rating,
        };

    test('missing or null rating reads as null and is omitted from toJson', () {
      final missing = SkinCareProduct.fromJson(baseJson());
      expect(missing.rating, isNull);
      expect(missing.toJson().containsKey('rating'), isFalse);

      final explicitNull = SkinCareProduct.fromJson(
        baseJson(includeRating: true, rating: null),
      );
      expect(explicitNull.rating, isNull);
    });

    test('valid ratings 1..5 round-trip through toJson and fromJson', () {
      for (var r = 1; r <= 5; r++) {
        final product = SkinCareProduct(id: r, name: 'P$r', rating: r);
        final json = product.toJson();
        expect(json['rating'], r);
        expect(SkinCareProduct.fromJson(json).rating, r);
      }
    });

    test('out-of-range or non-int rating on local read reads as null', () {
      for (final bad in [0, -1, 6, 99, 3.5, '4', true, <int>[]]) {
        final product = SkinCareProduct.fromJson(
          baseJson(includeRating: true, rating: bad),
        );
        expect(product.rating, isNull, reason: 'Expected null for $bad');
      }
    });

    test('constructor rejects out-of-range ratings and copyWith sets/clears',
        () {
      expect(
        () => SkinCareProduct(id: 1, name: 'P', rating: 0),
        throwsArgumentError,
      );
      expect(
        () => SkinCareProduct(id: 1, name: 'P', rating: 6),
        throwsArgumentError,
      );

      final p = SkinCareProduct(id: 1, name: 'P', rating: 4, note: 'wait 2 min');
      expect(p.copyWith(rating: 5).rating, 5);
      expect(p.copyWith(rating: 5).note, 'wait 2 min');
      expect(p.copyWith(clearRating: true).rating, isNull);
      expect(p.copyWith(clearRating: true).note, 'wait 2 min');
    });
  });

  group('Product rating does not change routine order, widget, or reminders',
      () {
    final unratedShelf = [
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

    final ratedShelf = [
      unratedShelf[0].copyWith(rating: 5),
      unratedShelf[1].copyWith(rating: 2),
      unratedShelf[2].copyWith(rating: 4),
      unratedShelf[3].copyWith(rating: 1),
    ];

    test('order, widget text, and notification text are identical', () {
      final monday = DateTime(2026, 12, 7, 20, 0);
      final unratedPlan = RoutinePlanner.generate(unratedShelf, today: monday);
      final ratedPlan = RoutinePlanner.generate(ratedShelf, today: monday);

      for (var day = 1; day <= 7; day++) {
        expect(
          ratedPlan.days[day]!.am.map((s) => s.product.id).toList(),
          unratedPlan.days[day]!.am.map((s) => s.product.id).toList(),
        );
        expect(
          ratedPlan.days[day]!.pm.map((s) => s.product.id).toList(),
          unratedPlan.days[day]!.pm.map((s) => s.product.id).toList(),
        );
        expect(ratedPlan.days[day]!.pmLabel, unratedPlan.days[day]!.pmLabel);
      }

      final unratedWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: unratedPlan,
        logs: const {},
        now: monday,
      );
      final ratedWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: ratedPlan,
        logs: const {},
        now: monday,
      );
      expect(ratedWidget.stepCount, unratedWidget.stepCount);
      expect(ratedWidget.stepNames, unratedWidget.stepNames);
      expect(ratedWidget.nightLabel, unratedWidget.nightLabel);

      final unratedAm = ReminderMessageBuilder.build(
        dayRoutine: unratedPlan.forDate(monday),
        isMorning: true,
      )!;
      final ratedAm = ReminderMessageBuilder.build(
        dayRoutine: ratedPlan.forDate(monday),
        isMorning: true,
      )!;
      final unratedPm = ReminderMessageBuilder.build(
        dayRoutine: unratedPlan.forDate(monday),
        isMorning: false,
      )!;
      final ratedPm = ReminderMessageBuilder.build(
        dayRoutine: ratedPlan.forDate(monday),
        isMorning: false,
      )!;
      expect(ratedAm.title, unratedAm.title);
      expect(ratedAm.body, unratedAm.body);
      expect(ratedPm.title, unratedPm.title);
      expect(ratedPm.body, unratedPm.body);
      expect(ratedPm.body, isNot(contains('/5')));
    });
  });

  group('BackupCodec and BackupService product rating', () {
    BackupData sampleBackup({int? rating}) => BackupData(
          exportedAt: DateTime(2026, 12, 6, 10, 0),
          products: [
            SkinCareProduct(
              id: 1,
              name: 'Gentle Cleanser',
              type: ProductType.cleanser,
              useTime: UseTime.both,
              rating: rating,
            ),
          ],
          dailyLogs: const {},
          reminderSettings: const ReminderSettings(),
          themeMode: 'system',
        );

    test('round-trips valid rating 1..5 and preserves schemaVersion 1', () {
      for (var r = 1; r <= 5; r++) {
        final backup = sampleBackup(rating: r);
        final encoded = BackupCodec.encode(backup);
        final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
        expect(rawMap['schemaVersion'], 1);

        final decoded = BackupCodec.decode(encoded);
        expect(decoded, isA<BackupDecodeSuccess>());
        final data = (decoded as BackupDecodeSuccess).data;
        expect(data, backup);
        expect(data.products.single.rating, r);
      }
    });

    test('old backup without rating imports as unrated (null)', () {
      final encoded = BackupCodec.encode(sampleBackup());
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      final firstProduct = (rawMap['data']['products'] as List).single as Map;
      expect(firstProduct.containsKey('rating'), isFalse);

      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      expect(
        (decoded as BackupDecodeSuccess).data.products.single.rating,
        isNull,
      );
    });

    test('invalid rating rejects entire backup import', () {
      for (final bad in [0, -1, 6, 3.5, '5', null, true]) {
        final rawMap =
            jsonDecode(BackupCodec.encode(sampleBackup())) as Map<String, dynamic>;
        ((rawMap['data']['products'] as List).single as Map)['rating'] = bad;
        final result = BackupCodec.decode(jsonEncode(rawMap));
        expect(result, isA<BackupDecodeError>(),
            reason: 'Expected error for rating=$bad');
        expect(
          (result as BackupDecodeError).failure.type,
          BackupDecodeFailureType.invalidProduct,
        );
      }
    });

    test('rollback restores original product ratings on write failure', () async {
      final originalProduct = SkinCareProduct(
        id: 1,
        name: 'Gentle Cleanser',
        rating: 5,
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

      expect(container.read(skinCareProductProvider).single.rating, 5);

      store.failOnWriteNumber = 6;
      final status = await container
          .read(backupServiceProvider)
          .applyBackup(sampleBackup(rating: 2));

      expect(status, BackupRestoreStatus.failedRolledBack);
      expect(store.data, equals(initialData));
      expect(container.read(skinCareProductProvider).single.rating, 5);
    });
  });
}
