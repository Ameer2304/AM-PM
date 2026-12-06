import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/track_product/domain/avoid_list.dart';

const String avoidListStorageKey = 'am_pm_avoid_list';

final avoidListProvider =
    StateNotifierProvider<AvoidListNotifier, List<String>>((ref) {
  return AvoidListNotifier(ref.read(sessionManagerProvider));
});

/// Persists the user's custom "Ingredients to avoid" list as one JSON array in
/// Hive (`am_pm_avoid_list`). Preserves corrupt payloads under
/// `am_pm_corrupt_avoid_list_<timestamp>`.
class AvoidListNotifier extends StateNotifier<List<String>> {
  final SessionManager _sessionManager;

  AvoidListNotifier(this._sessionManager)
      : super(_loadInitial(_sessionManager));

  static List<String> _loadInitial(SessionManager sessionManager) {
    final raw = sessionManager.getRaw(avoidListStorageKey);
    if (raw == null) return const <String>[];
    try {
      if (raw is String) {
        final decoded = jsonDecode(raw);
        final parsed = AvoidListRules.tryParseList(decoded);
        if (parsed != null) return parsed;
      }
      sessionManager.preserveCorruptValue(
        name: 'avoid_list',
        rawValue: raw,
      );
      return const <String>[];
    } catch (e) {
      AppLogger.logWarning(
        'Error loading avoid list: $e',
        tag: 'AvoidListNotifier',
      );
      sessionManager.preserveCorruptValue(
        name: 'avoid_list',
        rawValue: raw,
      );
      return const <String>[];
    }
  }

  Future<bool> _persist(List<String> next) async {
    try {
      if (next.isEmpty) {
        await _sessionManager.deleteStoredBuiltInType(avoidListStorageKey);
      } else {
        await _sessionManager.storeBuiltInType(
          avoidListStorageKey,
          jsonEncode(next),
        );
      }
      state = List<String>.unmodifiable(next);
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting avoid list: $e',
        tag: 'AvoidListNotifier',
      );
      return false;
    }
  }

  Future<({bool saved, AvoidListValidationError? error})> addEntry(
    String raw,
  ) async {
    final check = AvoidListRules.validateAdd(state, raw);
    if (check.error != null) {
      return (saved: false, error: check.error);
    }
    final ok = await _persist([...state, check.value!]);
    return (saved: ok, error: null);
  }

  Future<bool> removeEntry(String entry) async {
    final lower = entry.toLowerCase();
    final next = state.where((e) => e.toLowerCase() != lower).toList();
    if (next.length == state.length) return true;
    return _persist(next);
  }

  Future<bool> clearAll() async {
    if (state.isEmpty) return true;
    return _persist(const <String>[]);
  }
}
