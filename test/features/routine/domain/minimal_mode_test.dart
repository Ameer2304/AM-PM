import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/notifiers/minimal_mode_notifier.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

class _InMemoryStore implements KeyValueStore {
  final Map<String, dynamic> data;
  bool failWrites = false;

  _InMemoryStore([Map<String, dynamic>? initial])
      : data = Map<String, dynamic>.from(initial ?? const {});

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys.toList();

  @override
  Future<void> putRaw(String key, dynamic value) async {
    if (failWrites) throw StateError('disk full');
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    data.remove(key);
  }
}

void main() {
  group('MinimalModeNotifier storage and defaults', () {
    test('missing key defaults to false', () {
      final store = _InMemoryStore();
      final notifier = MinimalModeNotifier(SessionManager(store: store));
      expect(notifier.state, isFalse);
    });

    test('reads persisted true and false values', () {
      final storeTrue = _InMemoryStore({minimalModeStorageKey: true});
      expect(
        MinimalModeNotifier(SessionManager(store: storeTrue)).state,
        isTrue,
      );

      final storeFalse = _InMemoryStore({minimalModeStorageKey: false});
      expect(
        MinimalModeNotifier(SessionManager(store: storeFalse)).state,
        isFalse,
      );
    });

    test('corrupt non-bool value defaults to false and preserves raw copy', () {
      final store = _InMemoryStore({minimalModeStorageKey: 'yes'});
      final notifier = MinimalModeNotifier(SessionManager(store: store));
      expect(notifier.state, isFalse);
      final corruptKeys =
          store.data.keys.where((k) => k.startsWith('am_pm_corrupt_minimal_mode_'));
      expect(corruptKeys, isNotEmpty);
      expect(store.data[corruptKeys.first], 'yes');
    });

    test('setMinimalMode persists value and resetToDefault turns it off', () async {
      final store = _InMemoryStore();
      final notifier = MinimalModeNotifier(SessionManager(store: store));

      expect(await notifier.setMinimalMode(true), isTrue);
      expect(notifier.state, isTrue);
      expect(store.data[minimalModeStorageKey], isTrue);

      expect(await notifier.resetToDefault(), isTrue);
      expect(notifier.state, isFalse);
      expect(store.data[minimalModeStorageKey], isFalse);
    });

    test('storage write failure keeps prior state and returns false', () async {
      final store = _InMemoryStore();
      final notifier = MinimalModeNotifier(SessionManager(store: store));
      store.failWrites = true;

      expect(await notifier.setMinimalMode(true), isFalse);
      expect(notifier.state, isFalse);
    });
  });

  group('Minimal mode does not alter backup schema', () {
    test('schemaVersion stays 1 and backup omits UI-only minimal mode key', () {
      final encoded = BackupCodec.encode(
        BackupData(
          exportedAt: DateTime.utc(2026, 12, 6, 12, 0),
          products: [
            SkinCareProduct(
              id: 1,
              name: 'Cleanser',
              type: ProductType.cleanser,
              useTime: UseTime.both,
            ),
          ],
          dailyLogs: const <String, DailyLogRecord>{},
          reminderSettings: const ReminderSettings(),
          themeMode: 'system',
          routineConfig: RoutineConfig.defaults,
        ),
      );
      expect(encoded.contains('minimalMode'), isFalse);
      expect(encoded.contains(minimalModeStorageKey), isFalse);
      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
    });
  });
}
