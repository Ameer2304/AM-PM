import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/routine/domain/travel_mode.dart';

const String travelModeStorageKey = 'am_pm_travel_mode';

final travelModeProvider =
    StateNotifierProvider<TravelModeNotifier, TravelMode?>((ref) {
  return TravelModeNotifier(ref.read(sessionManagerProvider));
});

/// Persists optional travel mode date range (`AMPM-067`).
class TravelModeNotifier extends StateNotifier<TravelMode?> {
  final SessionManager _sessionManager;

  TravelModeNotifier(this._sessionManager) : super(null) {
    _load();
  }

  void _load() {
    final raw = _sessionManager.getRaw(travelModeStorageKey);
    if (raw == null) return;
    try {
      final parsed = _sessionManager.getCachedObject<TravelMode?>(
        travelModeStorageKey,
        TravelMode.tryFromJson,
      );
      if (parsed == null) {
        _sessionManager.preserveCorruptValue(
          name: 'travel_mode',
          rawValue: raw,
        );
        return;
      }
      if (parsed.isExpiredOn(DateTime.now())) {
        _sessionManager.deleteStoredBuiltInType(travelModeStorageKey);
        return;
      }
      state = parsed;
    } catch (e) {
      AppLogger.logWarning(
        'Error loading travel mode: $e',
        tag: 'TravelModeNotifier',
      );
      _sessionManager.preserveCorruptValue(name: 'travel_mode', rawValue: raw);
    }
  }

  Future<bool> save(TravelMode mode) async {
    try {
      await _sessionManager.storeObject<TravelMode>(
        travelModeStorageKey,
        mode,
        (obj) => obj.toJson(),
      );
      state = mode;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error saving travel mode: $e',
        tag: 'TravelModeNotifier',
      );
      return false;
    }
  }

  Future<bool> clear() async {
    try {
      await _sessionManager.deleteStoredBuiltInType(travelModeStorageKey);
      state = null;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error clearing travel mode: $e',
        tag: 'TravelModeNotifier',
      );
      return false;
    }
  }
}
