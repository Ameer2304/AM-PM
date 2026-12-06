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
import 'package:am_pm/features/track_product/domain/avoid_list.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/avoid_list_notifier.dart';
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
  group('AvoidListRules validation and matching', () {
    test('trims valid entries and rejects empty, >40 chars, duplicates, and >20',
        () {
      final ok = AvoidListRules.validateAdd(const [], '  Fragrance  ');
      expect(ok.value, 'Fragrance');
      expect(ok.error, isNull);

      expect(
        AvoidListRules.validateAdd(const [], '   ').error,
        AvoidListValidationError.empty,
      );

      final exact40 = 'a' * maxAvoidEntryLength;
      expect(AvoidListRules.validateAdd(const [], exact40).value, exact40);
      expect(
        AvoidListRules.validateAdd(const [], 'a' * (maxAvoidEntryLength + 1))
            .error,
        AvoidListValidationError.tooLong,
      );

      // Case-insensitive duplicate rejection.
      expect(
        AvoidListRules.validateAdd(const ['Fragrance'], 'fragrance').error,
        AvoidListValidationError.duplicate,
      );
      expect(
        AvoidListRules.validateAdd(const ['Fragrance'], '  FRAGRANCE ').error,
        AvoidListValidationError.duplicate,
      );

      // 20-entry cap.
      final fullList = [for (var i = 1; i <= maxAvoidListEntries; i++) 'Item $i'];
      expect(fullList.length, 20);
      expect(
        AvoidListRules.validateAdd(fullList, 'Item 21').error,
        AvoidListValidationError.limitReached,
      );
      // Duplicate check triggers before or alongside cap.
      expect(
        AvoidListRules.validateAdd(fullList, 'item 1').error,
        AvoidListValidationError.duplicate,
      );
    });

    test('matches case-insensitive substring in product name or optional note',
        () {
      const avoid = ['Fragrance', 'Alcohol denat', 'Lavender'];

      // Match in name
      final nameMatches = AvoidListRules.findMatches(
        avoidList: avoid,
        name: 'Gentle FRAGRANCE-Free Toner',
      );
      expect(nameMatches, ['Fragrance']);
      expect(
        AvoidListRules.formatMatchLine(nameMatches),
        'Matches your avoid list: Fragrance',
      );

      // Match in note
      final noteMatches = AvoidListRules.findMatches(
        avoidList: avoid,
        name: 'Daily Sunscreen',
        note: 'contains alcohol denat near top',
      );
      expect(noteMatches, ['Alcohol denat']);
      expect(
        AvoidListRules.formatMatchLine(noteMatches),
        'Matches your avoid list: Alcohol denat',
      );

      // Match across both name and note in avoid-list order
      final bothMatches = AvoidListRules.findMatches(
        avoidList: avoid,
        name: 'Lavender Mist',
        note: 'light fragrance',
      );
      expect(bothMatches, ['Fragrance', 'Lavender']);
      expect(
        AvoidListRules.formatMatchLine(bothMatches),
        'Matches your avoid list: Fragrance, Lavender',
      );

      // No match
      expect(
        AvoidListRules.findMatches(
          avoidList: avoid,
          name: 'Barrier Cream',
          note: 'apply on damp skin',
        ),
        isEmpty,
      );
      expect(AvoidListRules.formatMatchLine(const []), isNull);
    });
  });

  group('AvoidListNotifier storage and corrupt preservation', () {
    test('missing reads as empty; add, remove, clearAll persist cleanly',
        () async {
      final store = _FakeStore();
      final notifier = AvoidListNotifier(SessionManager(store: store));
      expect(notifier.state, isEmpty);

      final added1 = await notifier.addEntry('  Fragrance ');
      expect(added1.saved, isTrue);
      expect(added1.error, isNull);
      expect(notifier.state, ['Fragrance']);
      expect(jsonDecode(store.data[avoidListStorageKey] as String), ['Fragrance']);

      final dup = await notifier.addEntry('fragrance');
      expect(dup.saved, isFalse);
      expect(dup.error, AvoidListValidationError.duplicate);
      expect(notifier.state, ['Fragrance']);

      final added2 = await notifier.addEntry('Menthol');
      expect(added2.saved, isTrue);
      expect(notifier.state, ['Fragrance', 'Menthol']);

      expect(await notifier.removeEntry('Fragrance'), isTrue);
      expect(notifier.state, ['Menthol']);

      expect(await notifier.clearAll(), isTrue);
      expect(notifier.state, isEmpty);
      expect(store.data.containsKey(avoidListStorageKey), isFalse);
    });

    test('preserves corrupt stored payloads under am_pm_corrupt_avoid_list_*',
        () {
      for (final corrupt in [
        'not json{',
        12345,
        jsonEncode({'not': 'a list'}),
        jsonEncode([123]),
        jsonEncode(['']),
        jsonEncode(['a' * 41]),
        jsonEncode(['Fragrance', 'fragrance']),
        jsonEncode([for (var i = 0; i < 21; i++) 'Item $i']),
      ]) {
        final store = _FakeStore({avoidListStorageKey: corrupt});
        final notifier = AvoidListNotifier(SessionManager(store: store));
        expect(notifier.state, isEmpty, reason: 'Expected empty for $corrupt');
        expect(
          store.keys
              .whereType<String>()
              .any((k) => k.startsWith('am_pm_corrupt_avoid_list_')),
          isTrue,
          reason: 'Expected corrupt backup for $corrupt',
        );
      }
    });

    test('Reset to defaults on RoutineConfig leaves avoid list alone',
        () async {
      final store = _FakeStore({
        avoidListStorageKey: jsonEncode(['Fragrance', 'Essential oil']),
      });
      final sm = SessionManager(store: store);
      final avoidNotifier = AvoidListNotifier(sm);
      final configNotifier = RoutineConfigNotifier(sm);
      await configNotifier.setRetinolNights(3);

      expect(await configNotifier.resetToDefaults(), isTrue);
      expect(avoidNotifier.state, ['Fragrance', 'Essential oil']);
      expect(
        jsonDecode(store.data[avoidListStorageKey] as String),
        ['Fragrance', 'Essential oil'],
      );
    });
  });

  group('Combined 1.15.0 fields leave routine, widget, and reminders unchanged',
      () {
    test(
        'plan order, widget summary, and reminder text identical with status, price, purchasedOn, and avoid list',
        () {
      final baselineShelf = [
        SkinCareProduct(
          id: 1,
          name: 'Gentle Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
        ),
        SkinCareProduct(
          id: 2,
          name: 'Fragrance Retinol Serum',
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

      final enrichedShelf = [
        baselineShelf[0].copyWith(
          status: ProductStatus.finished,
          priceCents: 3500,
          purchasedOn: DateTime(2026, 10, 1),
        ),
        baselineShelf[1].copyWith(
          status: ProductStatus.paused,
          priceCents: 8990,
          purchasedOn: DateTime(2026, 11, 2),
          note: 'contains Fragrance',
        ),
        baselineShelf[2].copyWith(
          status: ProductStatus.finished,
          priceCents: 5400,
          purchasedOn: DateTime(2026, 11, 15),
        ),
        baselineShelf[3].copyWith(
          status: ProductStatus.paused,
          priceCents: 4200,
          purchasedOn: DateTime(2026, 12, 1),
        ),
      ];

      // Even with an avoid list matching the retinol serum, RoutinePlanner is unaffected.
      expect(
        AvoidListRules.findMatches(
          avoidList: const ['Fragrance'],
          name: enrichedShelf[1].name,
          note: enrichedShelf[1].note,
        ),
        ['Fragrance'],
      );

      final monday = DateTime(2026, 12, 7, 20, 0);
      final basePlan = RoutinePlanner.generate(baselineShelf, today: monday);
      final enrichedPlan =
          RoutinePlanner.generate(enrichedShelf, today: monday);

      for (var day = 1; day <= 7; day++) {
        expect(
          enrichedPlan.days[day]!.am.map((s) => s.product.id).toList(),
          basePlan.days[day]!.am.map((s) => s.product.id).toList(),
        );
        expect(
          enrichedPlan.days[day]!.pm.map((s) => s.product.id).toList(),
          basePlan.days[day]!.pm.map((s) => s.product.id).toList(),
        );
        expect(enrichedPlan.days[day]!.pmLabel, basePlan.days[day]!.pmLabel);
      }

      final baseWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: basePlan,
        logs: const {},
        now: monday,
      );
      final enrichedWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: enrichedPlan,
        logs: const {},
        now: monday,
      );
      expect(enrichedWidget.stepCount, baseWidget.stepCount);
      expect(enrichedWidget.stepNames, baseWidget.stepNames);
      expect(enrichedWidget.nightLabel, baseWidget.nightLabel);

      final baseAm = ReminderMessageBuilder.build(
        dayRoutine: basePlan.forDate(monday),
        isMorning: true,
      )!;
      final enrichedAm = ReminderMessageBuilder.build(
        dayRoutine: enrichedPlan.forDate(monday),
        isMorning: true,
      )!;
      final basePm = ReminderMessageBuilder.build(
        dayRoutine: basePlan.forDate(monday),
        isMorning: false,
      )!;
      final enrichedPm = ReminderMessageBuilder.build(
        dayRoutine: enrichedPlan.forDate(monday),
        isMorning: false,
      )!;
      expect(enrichedAm.title, baseAm.title);
      expect(enrichedAm.body, baseAm.body);
      expect(enrichedPm.title, basePm.title);
      expect(enrichedPm.body, basePm.body);
    });
  });

  group('BackupCodec and BackupService avoidList', () {
    BackupData sampleBackup({List<String> avoidList = const []}) => BackupData(
          exportedAt: DateTime(2026, 12, 7, 10, 0),
          products: [
            SkinCareProduct(
              id: 1,
              name: 'Daily Serum',
              type: ProductType.serum,
              useTime: UseTime.both,
            ),
          ],
          dailyLogs: const {},
          reminderSettings: const ReminderSettings(),
          themeMode: 'system',
          avoidList: avoidList,
        );

    test('round-trips avoidList in schemaVersion 1 and omits when empty', () {
      final backup = sampleBackup(avoidList: const ['Fragrance', 'Menthol']);
      final encoded = BackupCodec.encode(backup);
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      expect(rawMap['schemaVersion'], 1);
      expect(rawMap['data']['avoidList'], ['Fragrance', 'Menthol']);

      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      final data = (decoded as BackupDecodeSuccess).data;
      expect(data, backup);
      expect(data.avoidList, ['Fragrance', 'Menthol']);
    });

    test('old backup without avoidList and explicit empty list import as empty',
        () {
      final encoded = BackupCodec.encode(sampleBackup());
      final rawMap = jsonDecode(encoded) as Map<String, dynamic>;
      expect((rawMap['data'] as Map).containsKey('avoidList'), isFalse);

      final decodedMissing = BackupCodec.decode(encoded);
      expect(decodedMissing, isA<BackupDecodeSuccess>());
      expect((decodedMissing as BackupDecodeSuccess).data.avoidList, isEmpty);

      rawMap['data']['avoidList'] = <String>[];
      final decodedEmpty = BackupCodec.decode(jsonEncode(rawMap));
      expect(decodedEmpty, isA<BackupDecodeSuccess>());
      expect((decodedEmpty as BackupDecodeSuccess).data.avoidList, isEmpty);
    });

    test('invalid avoidList rejects entire backup import', () {
      final invalidCases = <dynamic>[
        'Fragrance',
        123,
        null,
        {'a': 'b'},
        [123],
        [''],
        ['   '],
        ['a' * 41],
        ['Fragrance', 'fragrance'],
        [for (var i = 1; i <= 21; i++) 'Item $i'],
      ];

      for (final bad in invalidCases) {
        final rawMap = jsonDecode(BackupCodec.encode(sampleBackup()))
            as Map<String, dynamic>;
        rawMap['data']['avoidList'] = bad;
        final result = BackupCodec.decode(jsonEncode(rawMap));
        expect(
          result,
          isA<BackupDecodeError>(),
          reason: 'Expected error for avoidList=$bad',
        );
        expect(
          (result as BackupDecodeError).failure.type,
          BackupDecodeFailureType.invalidSection,
        );
      }
    });

    test('applyBackup restores avoidList and rolls back on write failure',
        () async {
      final originalProduct = SkinCareProduct(id: 1, name: 'Daily Serum');
      final initialData = <String, dynamic>{
        themeStorageKey: 'light',
        routineConfigStorageKey: jsonEncode(RoutineConfig.defaults.toJson()),
        reminderSettingsStorageKey:
            jsonEncode(const ReminderSettings().toJson()),
        dailyLogStorageKey: jsonEncode(const <String, dynamic>{}),
        dayOverridesStorageKey: jsonEncode(const <String, dynamic>{}),
        avoidListStorageKey: jsonEncode(['Fragrance']),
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

      expect(container.read(avoidListProvider), ['Fragrance']);

      // Fail on the last write (products write #7 when irritationMode is absent & avoidList is non-empty).
      store.failOnWriteNumber = 7;
      final failedStatus = await container
          .read(backupServiceProvider)
          .applyBackup(sampleBackup(avoidList: const ['Menthol', 'Linalool']));

      expect(failedStatus, BackupRestoreStatus.failedRolledBack);
      expect(store.data, equals(initialData));
      expect(container.read(avoidListProvider), ['Fragrance']);

      // Now succeed and verify restored avoidList.
      store.failOnWriteNumber = null;
      final okStatus = await container
          .read(backupServiceProvider)
          .applyBackup(sampleBackup(avoidList: const ['Menthol', 'Linalool']));
      expect(okStatus, BackupRestoreStatus.success);
      expect(container.read(avoidListProvider), ['Menthol', 'Linalool']);

      // Restoring an old backup without avoidList clears avoidList.
      final oldOk = await container
          .read(backupServiceProvider)
          .applyBackup(sampleBackup());
      expect(oldOk, BackupRestoreStatus.success);
      expect(container.read(avoidListProvider), isEmpty);
      expect(store.data.containsKey(avoidListStorageKey), isFalse);
    });
  });
}
