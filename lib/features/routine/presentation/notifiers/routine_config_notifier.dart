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
      if (raw == null) return RoutineConfig.defaults;
      final parsed = RoutineConfig.tryFromStorageJsonString(raw);
      if (parsed != null) return parsed;
      sessionManager.preserveCorruptValue(
        name: 'routine_config',
        rawValue: raw,
      );
      return RoutineConfig.defaults;
    } catch (e) {
      AppLogger.logWarning(
        'Error loading routine config: $e',
        tag: 'RoutineConfigNotifier',
      );
      return RoutineConfig.defaults;
    }
  }

  Future<bool> _saveNext(RoutineConfig? next) async {
    if (next == null || next == state) return true;
    try {
      await _sessionManager.storeObject<RoutineConfig>(
        routineConfigStorageKey,
        next,
        (obj) => obj.toJson(),
      );
      state = next;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting routine config: $e',
        tag: 'RoutineConfigNotifier',
      );
      return false;
    }
  }

  Future<bool> applyExperienceLevel(ExperienceLevel level) =>
      _saveNext(state.withExperienceLevel(level));

  Future<bool> setRetinolNights(int value) =>
      _saveNext(state.withRetinolNights(value));

  Future<bool> setAhaNights(int value) =>
      _saveNext(state.withAhaNights(value));

  Future<bool> setMaskNights(int value) =>
      _saveNext(state.withMaskNights(value));

  Future<bool> setBufferRetinol(bool value) =>
      _saveNext(state.withBufferRetinol(value));

  Future<bool> applyConfig(RoutineConfig config) => _saveNext(config);

  Future<bool> resetToDefaults() => _saveNext(RoutineConfig.defaults);
}
