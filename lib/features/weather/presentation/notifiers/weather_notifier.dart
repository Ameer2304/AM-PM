import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/weather/domain/weather_models.dart';

/// Device-local Hive key for optional Weather & UV guidance (`AMPM-021`).
/// Excluded from `schemaVersion: 1` backups.
const String weatherUvStorageKey = 'am_pm_weather_uv';

final weatherProvider =
    StateNotifierProvider<WeatherNotifier, WeatherSettingsState>((ref) {
  return WeatherNotifier(ref.read(sessionManagerProvider));
});

/// Persists Weather & UV opt-in state, chosen city, and cached reading in Hive
/// with write-failure rollback and corrupt-payload preservation.
class WeatherNotifier extends StateNotifier<WeatherSettingsState> {
  final SessionManager _sessionManager;

  WeatherNotifier(this._sessionManager) : super(_loadInitial(_sessionManager));

  static WeatherSettingsState _loadInitial(SessionManager sessionManager) {
    try {
      final raw = sessionManager.getRaw(weatherUvStorageKey);
      if (raw == null) return const WeatherSettingsState();
      if (raw is! String || raw.isEmpty) {
        sessionManager.preserveCorruptValue(
          name: 'weather_uv',
          rawValue: raw,
        );
        return const WeatherSettingsState();
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        sessionManager.preserveCorruptValue(
          name: 'weather_uv',
          rawValue: raw,
        );
        return const WeatherSettingsState();
      }
      return WeatherSettingsState.fromJson(Map<String, dynamic>.from(decoded));
    } catch (e) {
      final raw = sessionManager.getRaw(weatherUvStorageKey);
      if (raw != null) {
        sessionManager.preserveCorruptValue(
          name: 'weather_uv',
          rawValue: raw,
        );
      }
      AppLogger.logWarning(
        'Error loading weather settings: $e',
        tag: 'WeatherNotifier',
      );
      return const WeatherSettingsState();
    }
  }

  Future<bool> _save(WeatherSettingsState next) async {
    try {
      await _sessionManager.storeObject<WeatherSettingsState>(
        weatherUvStorageKey,
        next,
        (s) => s.toJson(),
      );
      state = next;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error saving weather settings: $e',
        tag: 'WeatherNotifier',
      );
      return false;
    }
  }

  Future<bool> setEnabled(bool enabled) =>
      _save(state.copyWith(enabled: enabled));

  Future<bool> setLocation(WeatherLocation location) {
    final locationChanged = state.location != location;
    return _save(
      state.copyWith(
        enabled: true,
        location: location,
        clearSnapshot: locationChanged,
      ),
    );
  }

  Future<bool> clearLocation() => _save(
        state.copyWith(
          enabled: false,
          clearLocation: true,
          clearSnapshot: true,
        ),
      );

  Future<bool> saveSnapshot(WeatherSnapshot snapshot) =>
      _save(state.copyWith(lastSnapshot: snapshot));
}
