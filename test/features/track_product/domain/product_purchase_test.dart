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
import 'package:am_pm/features/track_product/presentation/notifiers/currency_label_notifier.dart';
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
  group('SkinCareProduct purchase price and date JSON & helpers', () {
    Map<String, dynamic> baseJson({
      dynamic priceCents,
      bool includePrice = false,
      dynamic purchasedOn,
      bool includePurchasedOn = false,
    }) =>
        {
          'id': 10,
          'name': 'Barrier Cream',
          'type': 'moisturizer',
          'useTime': 'both',
          'actives': <String>[],
          if (includePrice) 'priceCents': priceCents,
          if (includePurchasedOn) 'purchasedOn': purchasedOn,
        };

    test('missing priceCents and purchasedOn read as null and are omitted', () {
      final product = SkinCareProduct.fromJson(baseJson());
      expect(product.priceCents, isNull);
      expect(product.purchasedOn, isNull);
      final json = product.toJson();
      expect(json.containsKey('priceCents'), isFalse);
      expect(json.containsKey('purchasedOn'), isFalse);
    });

    test('valid priceCents (0 and positive) and date-only purchasedOn round-trip',
        () {
      final p0 = SkinCareProduct(
        id: 1,
        name: 'Sample',
        priceCents: 0,
        purchasedOn: DateTime(2026, 12, 1, 18, 45),
      );
      expect(p0.priceCents, 0);
      expect(p0.purchasedOn, DateTime(2026, 12, 1));
      final j0 = p0.toJson();
      expect(j0['priceCents'], 0);
      expect(j0['purchasedOn'], '2026-12-01');
      final r0 = SkinCareProduct.fromJson(j0);
      expect(r0.priceCents, 0);
      expect(r0.purchasedOn, DateTime(2026, 12, 1));

      final p1 = SkinCareProduct(
        id: 2,
        name: 'Serum',
        priceCents: 4990,
        purchasedOn: DateTime(2026, 5, 9),
      );
      final j1 = p1.toJson();
      expect(j1['priceCents'], 4990);
      expect(j1['purchasedOn'], '2026-05-09');
      expect(SkinCareProduct.fromJson(j1).priceCents, 4990);
      expect(SkinCareProduct.fromJson(j1).purchasedOn, DateTime(2026, 5, 9));

      // copyWith and clear flags
      final cleared = p1.copyWith(clearPriceCents: true, clearPurchasedOn: true);
      expect(cleared.priceCents, isNull);
      expect(cleared.purchasedOn, isNull);
    });

    test('constructor rejects negative priceCents', () {
      expect(
        () => SkinCareProduct(id: 1, name: 'Bad', priceCents: -1),
        throwsArgumentError,
      );
    });

    test('negative or non-int priceCents on local read defaults to null', () {
      for (final bad in [-1, -500, 12.5, '4990', true, null, <int>[]]) {
        final product = SkinCareProduct.fromJson(
          baseJson(includePrice: true, priceCents: bad),
        );
        expect(product.priceCents, isNull, reason: 'Expected null for $bad');
      }
    });

    test('invalid purchasedOn on local read defaults to null', () {
      for (final bad in [
        '2026-02-30',
        '2026-13-01',
        '2026/12/01',
        '12-01-2026',
        'not-a-date',
        '',
        1790812800000,
        null,
      ]) {
        final product = SkinCareProduct.fromJson(
          baseJson(includePurchasedOn: true, purchasedOn: bad),
        );
        expect(product.purchasedOn, isNull, reason: 'Expected null for $bad');
      }
    });

    test('price input parsing and display formatting', () {
      expect(SkinCareProduct.tryParsePriceInput(''), isNull);
      expect(SkinCareProduct.tryParsePriceInput('   '), isNull);
      expect(SkinCareProduct.tryParsePriceInput('0'), 0);
      expect(SkinCareProduct.tryParsePriceInput('45'), 4500);
      expect(SkinCareProduct.tryParsePriceInput('45.5'), 4550);
      expect(SkinCareProduct.tryParsePriceInput('45.90'), 4590);
      expect(SkinCareProduct.tryParsePriceInput('.50'), 50);
      expect(SkinCareProduct.tryParsePriceInput('0.05'), 5);
      expect(SkinCareProduct.tryParsePriceInput('-10'), isNull);
      expect(SkinCareProduct.tryParsePriceInput('12.345'), isNull);
      expect(SkinCareProduct.tryParsePriceInput('12.3.4'), isNull);
      expect(SkinCareProduct.tryParsePriceInput('RM 45'), isNull);

      expect(SkinCareProduct.formatPriceInput(4990), '49.90');
      expect(SkinCareProduct.formatPriceInput(5), '0.05');
      expect(SkinCareProduct.formatPriceDisplay(4990), 'RM 49.90');
      expect(
        SkinCareProduct.formatPriceDisplay(4990, currency: 'USD'),
        'USD 49.90',
      );
      expect(
        SkinCareProduct.formatPriceDisplay(4990, currency: '   '),
        '49.90',
      );
    });
  });

  group('CurrencyLabelNotifier', () {
    test('defaults to RM, trims/persists custom label, and preserves corrupt',
        () async {
      final store = _FakeStore();
      final sm = SessionManager(store: store);
      final notifier = CurrencyLabelNotifier(sm);
      expect(notifier.state, 'RM');

      expect(await notifier.setCurrencyLabel('  USD  '), isTrue);
      expect(notifier.state, 'USD');
      expect(store.data[currencyLabelStorageKey], 'USD');

      // Blank resets to RM.
      expect(await notifier.setCurrencyLabel('   '), isTrue);
      expect(notifier.state, 'RM');

      // Corrupt non-string preserved under am_pm_corrupt_currency_label_*
      final corruptStore = _FakeStore({currencyLabelStorageKey: 12345});
      final corruptNotifier =
          CurrencyLabelNotifier(SessionManager(store: corruptStore));
      expect(corruptNotifier.state, 'RM');
      expect(
        corruptStore.keys.whereType<String>().any(
              (k) => k.startsWith('am_pm_corrupt_currency_label_'),
            ),
        isTrue,
      );
    });
  });

  group('price and purchase date do not change routine, widget, or reminders',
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

    final pricedShelf = [
      for (final p in plainShelf)
        p.copyWith(priceCents: 4990, purchasedOn: DateTime(2026, 11, 15)),
    ];

    test('plan order, widget text, and reminder text stay identical', () {
      final monday = DateTime(2026, 12, 7, 20, 0);
      final plainPlan = RoutinePlanner.generate(plainShelf, today: monday);
      final pricedPlan = RoutinePlanner.generate(pricedShelf, today: monday);

      for (var day = 1; day <= 7; day++) {
        expect(
          pricedPlan.days[day]!.am.map((s) => s.product.id).toList(),
          plainPlan.days[day]!.am.map((s) => s.product.id).toList(),
        );
        expect(
          pricedPlan.days[day]!.pm.map((s) => s.product.id).toList(),
          plainPlan.days[day]!.pm.map((s) => s.product.id).toList(),
        );
        expect(pricedPlan.days[day]!.pmLabel, plainPlan.days[day]!.pmLabel);
      }

      final plainWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: plainPlan,
        logs: const {},
        now: monday,
      );
      final pricedWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: pricedPlan,
        logs: const {},
        now: monday,
      );
      expect(pricedWidget.stepCount, plainWidget.stepCount);
      expect(pricedWidget.stepNames, plainWidget.stepNames);
      expect(pricedWidget.nightLabel, plainWidget.nightLabel);

      final plainPm = ReminderMessageBuilder.build(
        dayRoutine: plainPlan.forDate(monday),
        isMorning: false,
      )!;
      final pricedPm = ReminderMessageBuilder.build(
        dayRoutine: pricedPlan.forDate(monday),
        isMorning: false,
      )!;
      expect(pricedPm.title, plainPm.title);
      expect(pricedPm.body, plainPm.body);
      expect(pricedPm.body, isNot(contains('49.90')));
    });
  });

  group('BackupCodec and BackupService purchase price and date', () {
    BackupData sampleBackup({int? priceCents, DateTime? purchasedOn}) =>
        BackupData(
          exportedAt: DateTime(2026, 12, 7, 10, 0),
          products: [
            SkinCareProduct(
              id: 1,
              name: 'Daily Serum',
              type: ProductType.serum,
              useTime: UseTime.both,
              priceCents: priceCents,
              purchasedOn: purchasedOn,
            ),
          ],
          dailyLogs: const {},
          reminderSettings: const ReminderSettings(),
          themeMode: 'system',
        );

    test('round-trips priceCents (0 and positive) and purchasedOn in schema 1',
        () {
      final backup = sampleBackup(
        priceCents: 6850,
        purchasedOn: DateTime(2026, 11, 20),
      );
      final encoded = BackupCodec.encode(backup);
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      expect(rawMap['schemaVersion'], 1);
      expect(rawMap['data'].containsKey('currencyLabel'), isFalse);

      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      final data = (decoded as BackupDecodeSuccess).data;
      expect(data, backup);
      expect(data.products.single.priceCents, 6850);
      expect(data.products.single.purchasedOn, DateTime(2026, 11, 20));

      // Zero priceCents is valid.
      final zeroBackup = sampleBackup(priceCents: 0);
      final decodedZero = BackupCodec.decode(BackupCodec.encode(zeroBackup));
      expect(decodedZero, isA<BackupDecodeSuccess>());
      expect(
        (decodedZero as BackupDecodeSuccess).data.products.single.priceCents,
        0,
      );
    });

    test('old backup without priceCents/purchasedOn imports as null', () {
      final encoded = BackupCodec.encode(sampleBackup());
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      final productMap = (rawMap['data']['products'] as List).single as Map;
      expect(productMap.containsKey('priceCents'), isFalse);
      expect(productMap.containsKey('purchasedOn'), isFalse);

      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      final p = (decoded as BackupDecodeSuccess).data.products.single;
      expect(p.priceCents, isNull);
      expect(p.purchasedOn, isNull);
    });

    test('invalid priceCents rejects entire backup import', () {
      for (final bad in [-1, -100, 19.99, '4990', null, true, <int>[]]) {
        final rawMap = jsonDecode(BackupCodec.encode(sampleBackup()))
            as Map<String, dynamic>;
        ((rawMap['data']['products'] as List).single as Map)['priceCents'] =
            bad;
        final result = BackupCodec.decode(jsonEncode(rawMap));
        expect(
          result,
          isA<BackupDecodeError>(),
          reason: 'Expected error for priceCents=$bad',
        );
        expect(
          (result as BackupDecodeError).failure.type,
          BackupDecodeFailureType.invalidProduct,
        );
      }
    });

    test('invalid purchasedOn rejects entire backup import', () {
      for (final bad in [
        '2026-02-30',
        '2026-13-01',
        '2026/12/01',
        '2026-12-01T10:00:00',
        '',
        1790812800000,
        null,
        false,
      ]) {
        final rawMap = jsonDecode(BackupCodec.encode(sampleBackup()))
            as Map<String, dynamic>;
        ((rawMap['data']['products'] as List).single as Map)['purchasedOn'] =
            bad;
        final result = BackupCodec.decode(jsonEncode(rawMap));
        expect(
          result,
          isA<BackupDecodeError>(),
          reason: 'Expected error for purchasedOn=$bad',
        );
        expect(
          (result as BackupDecodeError).failure.type,
          BackupDecodeFailureType.invalidProduct,
        );
      }
    });

    test('rollback restores original priceCents and purchasedOn on failure',
        () async {
      final originalProduct = SkinCareProduct(
        id: 1,
        name: 'Daily Serum',
        priceCents: 4990,
        purchasedOn: DateTime(2026, 10, 5),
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

      expect(container.read(skinCareProductProvider).single.priceCents, 4990);
      expect(
        container.read(skinCareProductProvider).single.purchasedOn,
        DateTime(2026, 10, 5),
      );

      store.failOnWriteNumber = 6;
      final status = await container.read(backupServiceProvider).applyBackup(
            sampleBackup(
              priceCents: 1200,
              purchasedOn: DateTime(2026, 12, 1),
            ),
          );

      expect(status, BackupRestoreStatus.failedRolledBack);
      expect(store.data, equals(initialData));
      expect(container.read(skinCareProductProvider).single.priceCents, 4990);
      expect(
        container.read(skinCareProductProvider).single.purchasedOn,
        DateTime(2026, 10, 5),
      );
    });
  });
}
