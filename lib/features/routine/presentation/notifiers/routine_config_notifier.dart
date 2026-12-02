import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';

const String routineConfigStorageKey = 'am_pm_routine_config';

final routineConfigProvider =
    StateNotifierProvider<RoutineConfigNotifier, RoutineConfig>((ref) {
  return RoutineConfigNotifier(ref.read(sessionManagerProvider));
});

/// Persists user-configured weekly active and mask night counts in Hive.
class RoutineConfigNotifier extends StateNotifier<RoutineConfig> {
  final SessionManager _sessionManager;

  RoutineConfigNotifier(this._sessionManager)
      : super(_loadInitial(_sessionManager));

  static RoutineConfig _loadInitial(SessionManager sessionManager) {
    try {
      final raw = sessionManager.getRaw(routineConfigStorageKey);
      // Corrupt or missing values fall back to defaults without overwriting Hive.
      return raw is String
          ? RoutineConfig.fromStorageJsonString(raw)
          : RoutineConfig.defaults;
    } catch (e) {
      AppLogger.logWarning(
        'Error loading routine config: $e',
        tag: 'RoutineConfigNotifier',
      );
      return RoutineConfig.defaults;
    }
  }

  Future<void> _persist(RoutineConfig config) async {
    try {
      await _sessionManager.storeObject<RoutineConfig>(
        routineConfigStorageKey,
        config,
        (obj) => obj.toJson(),
      );
    } catch (e) {
      AppLogger.logWarning(
        'Error persisting routine config: $e',
        tag: 'RoutineConfigNotifier',
      );
    }
  }

  bool setRetinolNights(int value) {
    final next = state.withRetinolNights(value);
    if (next == null) return false;
    state = next;
    _persist(next);
    return true;
  }

  bool setAhaNights(int value) {
    final next = state.withAhaNights(value);
    if (next == null) return false;
    state = next;
    _persist(next);
    return true;
  }

  bool setMaskNights(int value) {
    final next = state.withMaskNights(value);
    if (next == null) return false;
    state = next;
    _persist(next);
    return true;
  }

  Future<void> resetToDefaults() async {
    state = RoutineConfig.defaults;
    await _persist(state);
  }
}
