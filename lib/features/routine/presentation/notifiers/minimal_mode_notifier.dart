import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';

const String minimalModeStorageKey = 'am_pm_minimal_mode';

final minimalModeProvider =
    StateNotifierProvider<MinimalModeNotifier, bool>((ref) {
  return MinimalModeNotifier(ref.read(sessionManagerProvider));
});

/// Persists the optional Minimal mode UI preference in Hive.
///
/// Minimal mode simplifies the Today view to the current slot and a large Done
/// button without changing routine plans, logs, or reminders.
class MinimalModeNotifier extends StateNotifier<bool> {
  final SessionManager _sessionManager;

  MinimalModeNotifier(this._sessionManager)
      : super(_loadInitial(_sessionManager));

  static bool _loadInitial(SessionManager sessionManager) {
    try {
      final raw = sessionManager.getRaw(minimalModeStorageKey);
      if (raw == null) return false;
      if (raw is bool) return raw;
      sessionManager.preserveCorruptValue(
        name: 'minimal_mode',
        rawValue: raw,
      );
      return false;
    } catch (e) {
      AppLogger.logWarning(
        'Error loading minimal mode: $e',
        tag: 'MinimalModeNotifier',
      );
      return false;
    }
  }

  Future<bool> setMinimalMode(bool value) async {
    if (value == state) return true;
    try {
      await _sessionManager.storeBool(minimalModeStorageKey, value);
      state = value;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting minimal mode: $e',
        tag: 'MinimalModeNotifier',
      );
      return false;
    }
  }

  Future<bool> resetToDefault() => setMinimalMode(false);
}
