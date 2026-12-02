import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:am_pm/cores/cores.dart';

const localCacheBox = "am_pm_local_cache";

/// Minimal key-value store abstraction backed by Hive in production and
/// in-memory fakes in unit tests.
abstract class KeyValueStore {
  dynamic getRaw(String key);
  Iterable<dynamic> get keys;
  Future<void> putRaw(String key, dynamic value);
  Future<void> deleteRaw(String key);
}

class _HiveKeyValueStore implements KeyValueStore {
  Box get _box => Hive.box(localCacheBox);

  @override
  dynamic getRaw(String key) => _box.get(key);

  @override
  Iterable<dynamic> get keys => _box.keys;

  @override
  Future<void> putRaw(String key, dynamic value) => _box.put(key, value);

  @override
  Future<void> deleteRaw(String key) => _box.delete(key);

  Future<void> reload() async {
    if (Hive.isBoxOpen(localCacheBox)) {
      await Hive.box(localCacheBox).close();
    }
    await Hive.openBox(localCacheBox);
  }
}

final sessionManagerProvider = Provider<SessionManager>(
  (ref) => SessionManager(),
);

class SessionManager {
  final KeyValueStore _store;

  SessionManager({KeyValueStore? store})
      : _store = store ?? _HiveKeyValueStore();

  /// Reopens the backing Hive box from disk so cross-isolate writes become
  /// visible in the current isolate. No-op for in-memory test stores.
  Future<void> reloadFromDisk() async {
    final store = _store;
    if (store is _HiveKeyValueStore) {
      await store.reload();
    }
  }

  Iterable<dynamic> get keys => _store.keys;

  Future<void> putRaw(String key, dynamic value) async {
    await _store.putRaw(key, value);
  }

  Future<void> storeBuiltInType(String key, String value) async {
    await _store.putRaw(key, value);
  }

  Future<String?> getCachedBuiltInType(String key) async {
    return _store.getRaw(key) as String?;
  }

  Future<void> storeObject<T>(
    String key,
    T object,
    Map<String, dynamic> Function(T obj) toJson,
  ) async {
    final json = toJson(object);
    final jsonString = jsonEncode(json);
    await _store.putRaw(key, jsonString);
  }

  T? getCachedObject<T>(
    String key,
    T Function(Map<String, dynamic> json) fromJson,
  ) {
    final jsonString = _store.getRaw(key);
    if (jsonString == null) return null;
    if (jsonString is! String) {
      throw FormatException(
        'Expected JSON string for $key, got ${jsonString.runtimeType}',
      );
    }
    if (jsonString.isEmpty) return null;
    final decoded = jsonDecode(jsonString);
    if (decoded is! Map) {
      throw FormatException('Expected JSON object for $key');
    }
    return fromJson(Map<String, dynamic>.from(decoded));
  }

  Future<void> storeObjectList<T>(
    String listKey,
    List<T> objects,
    Map<String, dynamic> Function(T obj) toJson,
  ) async {
    try {
      final jsonList = objects.map(toJson).toList();
      final jsonString = jsonEncode(jsonList);
      await _store.putRaw(listKey, jsonString);
    } catch (e) {
      AppLogger.logError(
        'Error storing object list under $listKey: $e',
        tag: 'SessionManager',
      );
      rethrow;
    }
  }

  List<T>? getObjectList<T>(
    String listKey,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final raw = _store.getRaw(listKey);
    if (raw == null) return null;
    if (raw is! String) {
      throw FormatException(
        'Expected JSON string for $listKey, got ${raw.runtimeType}',
      );
    }
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw FormatException('Expected JSON list for $listKey');
    }
    return decoded.map((item) {
      if (item is! Map) {
        throw FormatException('Expected JSON object item in $listKey');
      }
      return fromJson(Map<String, dynamic>.from(item));
    }).toList();
  }

  /// Preserves a corrupt/undecodable stored value under
  /// `am_pm_corrupt_<name>_<timestamp>`, keeping only the latest copy per
  /// [name] so subsequent edits never silently destroy it.
  Future<void> preserveCorruptValue({
    required String name,
    required dynamic rawValue,
    DateTime? now,
  }) async {
    final prefix = 'am_pm_corrupt_${name}_';
    final timestamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final backupKey = '$prefix$timestamp';
    final payload = rawValue is String ? rawValue : rawValue.toString();

    AppLogger.logWarning(
      'Corrupt stored value for "$name"; preserving raw payload under $backupKey',
      tag: 'SessionManager',
    );
    try {
      final oldKeys = _store.keys
          .whereType<String>()
          .where((k) => k.startsWith(prefix) && k != backupKey)
          .toList();
      for (final oldKey in oldKeys) {
        await _store.deleteRaw(oldKey);
      }
      await _store.putRaw(backupKey, payload);
    } catch (e) {
      AppLogger.logError(
        'Failed to preserve corrupt value under $backupKey: $e',
        tag: 'SessionManager',
      );
    }
  }

  Future<void> deleteStoredBuiltInType(String key) async {
    await _store.deleteRaw(key);
  }

  Future<void> storeBool(String key, bool value) async {
    await _store.putRaw(key, value);
  }

  bool? getBool(String key) {
    return _store.getRaw(key) as bool?;
  }

  dynamic getRaw(String key) {
    return _store.getRaw(key);
  }
}
