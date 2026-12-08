import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/routine/domain/retinol_ramp_up.dart';

const String retinolRampUpStorageKey = 'am_pm_retinol_ramp_up';

final retinolRampUpProvider =
    StateNotifierProvider<RetinolRampUpNotifier, RetinolRampUp?>((ref) {
  return RetinolRampUpNotifier(ref.read(sessionManagerProvider));
});

/// Persists optional confirm-only retinol ramp-up progress (`AMPM-007`).
class RetinolRampUpNotifier extends StateNotifier<RetinolRampUp?> {
  final SessionManager _sessionManager;

  RetinolRampUpNotifier(this._sessionManager) : super(null) {
    _load();
  }

  void _load() {
    final raw = _sessionManager.getRaw(retinolRampUpStorageKey);
    if (raw == null) return;
    try {
      final cached = _sessionManager.getCachedObject<RetinolRampUp?>(
        retinolRampUpStorageKey,
        RetinolRampUp.tryFromJson,
      );
      if (cached != null) {
        state = cached;
      } else {
        _sessionManager.preserveCorruptValue(
          name: 'retinol_ramp_up',
          rawValue: raw,
        );
      }
    } catch (e) {
      AppLogger.logWarning(
        'Error loading retinol ramp-up: $e',
        tag: 'RetinolRampUpNotifier',
      );
      _sessionManager.preserveCorruptValue(
        name: 'retinol_ramp_up',
        rawValue: raw,
      );
    }
  }

  Future<bool> start(DateTime today) async {
    final next = RetinolRampUp(
      startDate: today,
      currentNights: RetinolRampUp.minStepNights,
    );
    try {
      await _sessionManager.storeObject<RetinolRampUp>(
        retinolRampUpStorageKey,
        next,
        (obj) => obj.toJson(),
      );
      state = next;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error saving retinol ramp-up: $e',
        tag: 'RetinolRampUpNotifier',
      );
      return false;
    }
  }

  /// Raises retinol frequency by 1 night/week ONLY when explicitly confirmed.
  Future<int?> confirmStepUp(DateTime today) async {
    final current = state;
    final nextNights = current?.nextNights;
    if (current == null || nextNights == null) return null;
    final next = RetinolRampUp(startDate: today, currentNights: nextNights);
    try {
      await _sessionManager.storeObject<RetinolRampUp>(
        retinolRampUpStorageKey,
        next,
        (obj) => obj.toJson(),
      );
      state = next;
      return nextNights;
    } catch (e) {
      AppLogger.logError(
        'Error stepping up retinol ramp-up: $e',
        tag: 'RetinolRampUpNotifier',
      );
      return null;
    }
  }

  Future<bool> stop() async {
    try {
      await _sessionManager.deleteStoredBuiltInType(retinolRampUpStorageKey);
      state = null;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error stopping retinol ramp-up: $e',
        tag: 'RetinolRampUpNotifier',
      );
      return false;
    }
  }
}
