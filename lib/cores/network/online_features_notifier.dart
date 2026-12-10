import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';

/// Hive key for the optional Online features UI preference (excluded from backups).
const String onlineFeaturesStorageKey = 'am_pm_online_features';

final onlineFeaturesProvider =
    StateNotifierProvider<OnlineFeaturesNotifier, bool>((ref) {
  return OnlineFeaturesNotifier(ref.read(sessionManagerProvider));
});

/// Persists the "Online features" Settings toggle in Hive (default `true`).
///
/// When `false`, every optional online button is hidden or disabled and all
/// offline features continue working unchanged. Excluded from `schemaVersion: 1`
/// backups like other device-local UI preferences.
class OnlineFeaturesNotifier extends StateNotifier<bool> {
  final SessionManager _sessionManager;

  OnlineFeaturesNotifier(this._sessionManager)
      : super(_loadInitial(_sessionManager));

  static bool _loadInitial(SessionManager sessionManager) {
    try {
      final raw = sessionManager.getRaw(onlineFeaturesStorageKey);
      if (raw == null) return true;
      if (raw is bool) return raw;
      sessionManager.preserveCorruptValue(
        name: 'online_features',
        rawValue: raw,
      );
      return true;
    } catch (e) {
      AppLogger.logWarning(
        'Error loading online features preference: $e',
        tag: 'OnlineFeaturesNotifier',
      );
      return true;
    }
  }

  Future<bool> setEnabled(bool value) async {
    if (value == state) return true;
    try {
      await _sessionManager.storeBool(onlineFeaturesStorageKey, value);
      state = value;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting online features preference: $e',
        tag: 'OnlineFeaturesNotifier',
      );
      return false;
    }
  }

  Future<bool> resetToDefault() => setEnabled(true);
}
