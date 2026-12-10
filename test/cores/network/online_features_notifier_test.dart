import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/cores/network/online_features_notifier.dart';
import 'package:am_pm/cores/utils/session_manager.dart';

class _MemoryKeyValueStore implements KeyValueStore {
  final Map<String, dynamic> data = {};
  bool failWrites = false;

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys;

  @override
  Future<void> putRaw(String key, dynamic value) async {
    if (failWrites) throw Exception('Simulated Hive write error');
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    if (failWrites) throw Exception('Simulated Hive delete error');
    data.remove(key);
  }
}

void main() {
  group('OnlineFeaturesNotifier', () {
    test('defaults to true (ON) when storage key is missing', () {
      final store = _MemoryKeyValueStore();
      final notifier = OnlineFeaturesNotifier(SessionManager(store: store));
      expect(notifier.state, isTrue);
    });

    test('persists toggle state and resetToDefault leaves it ON', () async {
      final store = _MemoryKeyValueStore();
      final sm = SessionManager(store: store);
      final notifier = OnlineFeaturesNotifier(sm);

      expect(await notifier.setEnabled(false), isTrue);
      expect(notifier.state, isFalse);
      expect(store.data[onlineFeaturesStorageKey], isFalse);

      final reloaded = OnlineFeaturesNotifier(sm);
      expect(reloaded.state, isFalse);

      expect(await reloaded.resetToDefault(), isTrue);
      expect(reloaded.state, isTrue);
      expect(store.data[onlineFeaturesStorageKey], isTrue);
    });

    test('preserves corrupt stored value and falls back to ON', () {
      final store = _MemoryKeyValueStore();
      store.data[onlineFeaturesStorageKey] = 'not-a-bool';

      final notifier = OnlineFeaturesNotifier(SessionManager(store: store));
      expect(notifier.state, isTrue);
      expect(
        store.keys.whereType<String>().any(
              (k) => k.startsWith('am_pm_corrupt_online_features_'),
            ),
        isTrue,
      );
    });

    test('keeps prior state and returns false on Hive write failure', () async {
      final store = _MemoryKeyValueStore();
      final notifier = OnlineFeaturesNotifier(SessionManager(store: store));
      expect(notifier.state, isTrue);

      store.failWrites = true;
      expect(await notifier.setEnabled(false), isFalse);
      expect(notifier.state, isTrue);
    });
  });
}
