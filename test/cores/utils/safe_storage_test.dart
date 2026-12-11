import 'dart:convert';

import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/irritation_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';
import 'package:flutter_test/flutter_test.dart';

class _ControllableKeyValueStore implements KeyValueStore {
  final Map<String, dynamic> data;
  bool throwOnWrite = false;

  _ControllableKeyValueStore([Map<String, dynamic>? initial])
      : data = Map<String, dynamic>.from(initial ?? const {});

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys.toList();

  @override
  Future<void> putRaw(String key, dynamic value) async {
    if (throwOnWrite) {
      throw StateError('Disk full');
    }
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    data.remove(key);
  }
}

class _StubNotificationService extends LocalNotificationService {
  @override
  Future<void> cancelNotificationById(int id) async {}

  @override
  Future<bool> requestNotificationPermission() async => true;
}

void main() {
  group('SessionManager write error propagation', () {
    test('storeObjectList rethrows when underlying store fails', () async {
      final store = _ControllableKeyValueStore()..throwOnWrite = true;
      final session = SessionManager(store: store);

      await expectLater(
        session.storeObjectList<SkinCareProduct>(
          productsStorageKey,
          [SkinCareProduct(id: 1, name: 'Cleanser')],
          (p) => p.toJson(),
        ),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('Notifier save failures keep in-memory state consistent with storage',
      () {
    test('ProductNotifier add/update/delete return false and keep prior state',
        () async {
      final original = SkinCareProduct(id: 10, name: 'Gentle Cleanser');
      final store = _ControllableKeyValueStore({
        productsStorageKey: jsonEncode([original.toJson()]),
      });
      final notifier = ProductNotifier(
        SessionManager(store: store),
        _StubNotificationService(),
      );
      expect(notifier.state.map((p) => p.id), [10]);

      store.throwOnWrite = true;

      expect(
        await notifier.addProduct(SkinCareProduct(id: 11, name: 'Serum')),
        isFalse,
      );
      expect(notifier.state.map((p) => p.id), [10]);

      expect(
        await notifier.updateProduct(original.copyWith(name: 'Renamed')),
        isFalse,
      );
      expect(notifier.state.single.name, 'Gentle Cleanser');

      expect(await notifier.deleteProduct(10), isFalse);
      expect(notifier.state.map((p) => p.id), [10]);
    });

    test('DailyLogNotifier toggleStep returns false and matches storage',
        () async {
      final product = SkinCareProduct(id: 10, name: 'Cleanser');
      final dayRoutine = DayRoutine(
        pmLabel: 'Rest night',
        am: [RoutineStep(product: product, type: product.type)],
        pm: [RoutineStep(product: product, type: product.type)],
      );
      final store = _ControllableKeyValueStore();
      final notifier = DailyLogNotifier(SessionManager(store: store));

      store.throwOnWrite = true;
      final ok = await notifier.toggleStep(
        date: DateTime(2026, 12, 2),
        isMorning: true,
        productId: 10,
        dayRoutine: dayRoutine,
      );

      expect(ok, isFalse);
      expect(notifier.state, isEmpty);
      expect(store.data[dailyLogStorageKey], isNull);
    });

    test('ReminderSettingsNotifier returns failure and keeps prior state',
        () async {
      final store = _ControllableKeyValueStore();
      final notifier = ReminderSettingsNotifier(
        SessionManager(store: store),
        _StubNotificationService(),
      );

      store.throwOnWrite = true;

      expect(
        await notifier.setMorningEnabled(true),
        ReminderToggleResult.saveFailed,
      );
      expect(notifier.state.morningEnabled, isFalse);

      expect(
        await notifier.setMorningTime(const ReminderTime(hour: 8, minute: 0)),
        isFalse,
      );
      expect(notifier.state.morningTime, const ReminderTime(hour: 7, minute: 30));

      expect(await notifier.pauseForDays(3), isFalse);
      expect(notifier.state.pausedUntil, isNull);
    });

    test('RoutineConfigNotifier returns false and keeps prior state', () async {
      final store = _ControllableKeyValueStore();
      final notifier = RoutineConfigNotifier(SessionManager(store: store));

      store.throwOnWrite = true;
      expect(await notifier.setRetinolNights(3), isFalse);
      expect(notifier.state, RoutineConfig.defaults);
    });

    test('ThemeModeNotifier returns false and keeps prior state', () async {
      final store = _ControllableKeyValueStore();
      final notifier = ThemeModeNotifier(SessionManager(store: store));

      store.throwOnWrite = true;
      expect(await notifier.toggleTheme(ThemeMode.dark), isFalse);
      expect(notifier.state, ThemeMode.system);
    });

    test('DayOverridesNotifier returns false and keeps prior state', () async {
      final store = _ControllableKeyValueStore();
      final notifier = DayOverridesNotifier(
        SessionManager(store: store),
        now: () => DateTime(2026, 12, 2),
      );

      store.throwOnWrite = true;
      expect(
        await notifier.setSlotOverride(
          date: DateTime(2026, 12, 2),
          slot: WidgetSlot.night,
          override: SlotOverride.skipSlot,
        ),
        isFalse,
      );
      expect(notifier.state, isEmpty);
      expect(store.data[dayOverridesStorageKey], isNull);
    });

    test('IrritationModeNotifier returns false and keeps prior state',
        () async {
      final store = _ControllableKeyValueStore();
      final notifier = IrritationModeNotifier(
        SessionManager(store: store),
        now: () => DateTime(2026, 12, 3),
      );

      store.throwOnWrite = true;
      expect(
        await notifier.start(
          severity: IrritationSeverity.mild,
          days: 3,
          gentleRestart: true,
        ),
        isFalse,
      );
      expect(notifier.state, isNull);
      expect(store.data[irritationModeStorageKey], isNull);
    });
  });

  group('Corrupt stored values are preserved under am_pm_corrupt_<name>_<ts>',
      () {
    test('preserves raw corrupt payload on startup and keeps only latest copy',
        () async {
      const corruptPayload = '{not valid json';
      final store = _ControllableKeyValueStore({
        productsStorageKey: corruptPayload,
        'am_pm_corrupt_products_1000': 'older corrupt',
        dailyLogStorageKey: corruptPayload,
        reminderSettingsStorageKey: corruptPayload,
        routineConfigStorageKey: corruptPayload,
        dayOverridesStorageKey: corruptPayload,
        irritationModeStorageKey: corruptPayload,
        themeStorageKey: 'invalid-theme',
      });
      final session = SessionManager(store: store);

      final products = ProductNotifier(session, _StubNotificationService());
      final logs = DailyLogNotifier(session);
      final reminders =
          ReminderSettingsNotifier(session, _StubNotificationService());
      final routine = RoutineConfigNotifier(session);
      final overrides = DayOverridesNotifier(
        session,
        now: () => DateTime(2026, 12, 2),
      );
      final irritation = IrritationModeNotifier(
        session,
        now: () => DateTime(2026, 12, 2),
      );
      final theme = ThemeModeNotifier(session);

      // Flush microtasks from best-effort preserveCorruptValue calls.
      await Future<void>.delayed(Duration.zero);

      expect(products.state, isEmpty);
      expect(logs.state, isEmpty);
      expect(reminders.state, const ReminderSettings());
      expect(routine.state, RoutineConfig.defaults);
      expect(overrides.state, isEmpty);
      expect(irritation.state, isNull);
      expect(theme.state, ThemeMode.system);

      // Each corrupt key has exactly one preserved backup holding the raw value.
      for (final entry in {
        'products': corruptPayload,
        'daily_logs': corruptPayload,
        'reminder_settings': corruptPayload,
        'routine_config': corruptPayload,
        'day_overrides': corruptPayload,
        'irritation_mode': corruptPayload,
        'theme_mode': 'invalid-theme',
      }.entries) {
        final matchingKeys = store.data.keys
            .where((k) => k.startsWith('am_pm_corrupt_${entry.key}_'))
            .toList();
        expect(matchingKeys.length, 1, reason: 'Expected 1 key for ${entry.key}');
        expect(store.data[matchingKeys.single], entry.value);
      }

      // Old corrupt backup for products was pruned.
      expect(store.data.containsKey('am_pm_corrupt_products_1000'), isFalse);

      // A subsequent edit overwrites the live key, NOT the preserved corrupt backup.
      expect(
        await products.addProduct(SkinCareProduct(id: 1, name: 'New Cleanser')),
        isTrue,
      );
      final productCorruptKey = store.data.keys
          .singleWhere((k) => k.startsWith('am_pm_corrupt_products_'));
      expect(store.data[productCorruptKey], corruptPayload);
    });

    test('SessionManager.getBool type-checks bool/null and preserves string/int as corrupt',
        () async {
      final store = _ControllableKeyValueStore({
        'am_pm_flag_true': true,
        'am_pm_flag_false': false,
        'am_pm_flag_str': 'true',
        'am_pm_flag_int': 1,
      });
      final session = SessionManager(store: store);

      expect(session.getBool('am_pm_flag_true'), isTrue);
      expect(session.getBool('am_pm_flag_false'), isFalse);
      expect(session.getBool('am_pm_flag_missing'), isNull);
      expect(session.getBool('am_pm_flag_str'), isNull);
      expect(session.getBool('am_pm_flag_int'), isNull);

      await Future<void>.delayed(Duration.zero);

      final strCorruptKeys = store.data.keys
          .where((k) => k.startsWith('am_pm_corrupt_flag_str_'))
          .toList();
      final intCorruptKeys = store.data.keys
          .where((k) => k.startsWith('am_pm_corrupt_flag_int_'))
          .toList();
      expect(strCorruptKeys, hasLength(1));
      expect(store.data[strCorruptKeys.single], 'true');
      expect(intCorruptKeys, hasLength(1));
      expect(store.data[intCorruptKeys.single], '1');
      // Valid booleans and missing keys do not create corrupt entries.
      expect(
        store.data.keys.where((k) => k.startsWith('am_pm_corrupt_flag_true_')),
        isEmpty,
      );
      expect(
        store.data.keys.where((k) => k.startsWith('am_pm_corrupt_flag_missing_')),
        isEmpty,
      );
    });
  });
}
