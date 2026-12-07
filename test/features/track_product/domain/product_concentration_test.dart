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
  group('SkinCareProduct concentration JSON and validation', () {
    Map<String, dynamic> baseJson({
      dynamic concentration,
      bool includeConcentration = false,
    }) =>
        {
          'id': 10,
          'name': 'Retinol Serum',
          'type': 'treatment',
          'useTime': 'pm',
          'actives': <String>['retinol'],
          if (includeConcentration) 'concentration': concentration,
        };

    test('missing or empty concentration reads as null and is omitted in JSON',
        () {
      final missing = SkinCareProduct.fromJson(baseJson());
      expect(missing.concentration, isNull);
      expect(missing.toJson().containsKey('concentration'), isFalse);

      final whitespace = SkinCareProduct(
        id: 1,
        name: 'Serum',
        concentration: '   ',
      );
      expect(whitespace.concentration, isNull);
      expect(whitespace.toJson().containsKey('concentration'), isFalse);
    });

    test('valid concentration trims, round-trips, and copyWith updates/clears',
        () {
      final p = SkinCareProduct(
        id: 1,
        name: 'Retinol',
        concentration: '  0.5%  ',
      );
      expect(p.concentration, '0.5%');
      expect(p.toJson()['concentration'], '0.5%');
      expect(SkinCareProduct.fromJson(p.toJson()).concentration, '0.5%');

      final updated = p.copyWith(concentration: '1%');
      expect(updated.concentration, '1%');
      expect(updated.copyWith(clearConcentration: true).concentration, isNull);
    });

    test('constructor rejects concentration longer than 20 characters', () {
      expect(
        () => SkinCareProduct(
          id: 1,
          name: 'Serum',
          concentration: 'a' * (SkinCareProduct.maxConcentrationLength + 1),
        ),
        throwsArgumentError,
      );
      final maxLen = SkinCareProduct(
        id: 1,
        name: 'Serum',
        concentration: 'a' * SkinCareProduct.maxConcentrationLength,
      );
      expect(
        maxLen.concentration!.length,
        SkinCareProduct.maxConcentrationLength,
      );
    });

    test('invalid or over-length local concentration reads as null', () {
      for (final bad in [
        10,
        true,
        null,
        '',
        '   ',
        'x' * (SkinCareProduct.maxConcentrationLength + 1),
      ]) {
        final product = SkinCareProduct.fromJson(
          baseJson(includeConcentration: true, concentration: bad),
        );
        expect(product.concentration, isNull, reason: 'Expected null for $bad');
      }
    });
  });

  group('Concentration does not alter routine, widget, or reminders', () {
    test('plan order, widget snapshot, and reminder text stay identical', () {
      final today = DateTime(2026, 12, 7);
      final plain = [
        SkinCareProduct(
          id: 1,
          name: 'Gentle Cleanser',
          type: ProductType.cleanser,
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
          name: 'Moisturizer',
          type: ProductType.moisturizer,
        ),
      ];
      final withConc = [
        plain[0],
        plain[1].copyWith(concentration: '0.5%'),
        plain[2].copyWith(concentration: '5% panthenol'),
      ];

      final planA = RoutinePlanner.generate(plain, today: today);
      final planB = RoutinePlanner.generate(withConc, today: today);
      for (var day = 1; day <= 7; day++) {
        expect(
          planB.days[day]!.pm.map((s) => s.product.id).toList(),
          planA.days[day]!.pm.map((s) => s.product.id).toList(),
        );
      }
      expect(planB.warnings.length, planA.warnings.length);

      final msgA = ReminderMessageBuilder.build(
        isMorning: false,
        dayRoutine: planA.forDate(today),
      )!;
      final msgB = ReminderMessageBuilder.build(
        isMorning: false,
        dayRoutine: planB.forDate(today),
      )!;
      expect(msgB.title, msgA.title);
      expect(msgB.body, msgA.body);
      expect(msgB.body.contains('0.5%'), isFalse);

      final widgetA = WidgetSummaryBuilder.buildSlotSummary(
        plan: planA,
        logs: const {},
        now: DateTime(2026, 12, 7, 20),
      );
      final widgetB = WidgetSummaryBuilder.buildSlotSummary(
        plan: planB,
        logs: const {},
        now: DateTime(2026, 12, 7, 20),
      );
      expect(widgetB.stepNames, widgetA.stepNames);
      expect(widgetB.stepNames.join(' ').contains('0.5%'), isFalse);
    });
  });

  group('BackupCodec and BackupService concentration handling', () {
    BackupData sampleBackup(List<SkinCareProduct> products) => BackupData(
          exportedAt: DateTime(2026, 12, 7, 10),
          appVersion: backupAppVersion,
          products: products,
          dailyLogs: const {},
          reminderSettings: const ReminderSettings(),
          themeMode: 'light',
        );

    test('round-trips concentration in schemaVersion 1 backup', () {
      final raw = BackupCodec.encode(
        sampleBackup([
          SkinCareProduct(
            id: 1,
            name: 'Niacinamide',
            concentration: '10%',
          ),
          SkinCareProduct(id: 2, name: 'Cleanser'),
        ]),
      );
      final decoded = BackupCodec.decode(raw);
      expect(decoded, isA<BackupDecodeSuccess>());
      final data = (decoded as BackupDecodeSuccess).data;
      expect(data.products[0].concentration, '10%');
      expect(data.products[1].concentration, isNull);
    });

    test('legacy backup without concentration imports cleanly as null', () {
      final raw = BackupCodec.encode(
        sampleBackup([SkinCareProduct(id: 1, name: 'Legacy Cleanser')]),
      );
      expect(raw.contains('"concentration"'), isFalse);
      final decoded = BackupCodec.decode(raw);
      expect(decoded, isA<BackupDecodeSuccess>());
      expect(
        (decoded as BackupDecodeSuccess).data.products.first.concentration,
        isNull,
      );
    });

    test('rejects invalid or over-length concentration in backup', () {
      final raw = BackupCodec.encode(
        sampleBackup([
          SkinCareProduct(id: 1, name: 'Serum', concentration: '5%'),
        ]),
      );
      for (final bad in [123, true, null, 'z' * 21]) {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        ((map['data'] as Map)['products'] as List)[0]['concentration'] = bad;
        final result = BackupCodec.decode(jsonEncode(map));
        expect(result, isA<BackupDecodeError>());
        expect(
          (result as BackupDecodeError).failure.type,
          BackupDecodeFailureType.invalidProduct,
        );
      }
    });

    test('atomic restore rolls back existing products on write failure',
        () async {
      final original = SkinCareProduct(
        id: 1,
        name: 'Original Serum',
        concentration: '2%',
      );
      final store = _FakeStore({
        productsStorageKey: jsonEncode([original.toJson()]),
      });
      final notif = _FakeNotificationService();
      final container = ProviderContainer(
        overrides: [
          sessionManagerProvider.overrideWithValue(SessionManager(store: store)),
          notificationServiceProvider.overrideWithValue(notif),
          routineReminderServiceProvider
              .overrideWithValue(_FakeRoutineReminderService(notif)),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(skinCareProductProvider).first.concentration,
        '2%',
      );

      // Fail on the last write (productsStorageKey) after earlier keys write.
      store.failOnWriteNumber = 6;
      final incoming = sampleBackup([
        SkinCareProduct(
          id: 99,
          name: 'Incoming Serum',
          concentration: '10%',
        ),
      ]);
      final status =
          await container.read(backupServiceProvider).applyBackup(incoming);
      expect(status, BackupRestoreStatus.failedRolledBack);
      expect(
        container.read(skinCareProductProvider).first.concentration,
        '2%',
      );
      // Silence unused imports if not directly referenced.
      expect(dailyLogStorageKey, isNotEmpty);
      expect(reminderSettingsStorageKey, isNotEmpty);
      expect(dayOverridesStorageKey, isNotEmpty);
      expect(routineConfigStorageKey, isNotEmpty);
    });
  });
}
