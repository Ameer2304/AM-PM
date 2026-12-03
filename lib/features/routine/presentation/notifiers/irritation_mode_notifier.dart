import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';

const String irritationModeStorageKey = 'am_pm_irritation_mode';

final irritationModeProvider =
    StateNotifierProvider<IrritationModeNotifier, IrritationMode?>((ref) {
  final sessionManager = ref.read(sessionManagerProvider);
  return IrritationModeNotifier(sessionManager);
});

/// Persists the current [IrritationMode] in Hive under
/// [irritationModeStorageKey] with persist-before-mutate rollback and corrupt
/// payload preservation.
class IrritationModeNotifier extends StateNotifier<IrritationMode?> {
  final SessionManager _sessionManager;
  final DateTime Function() _now;

  IrritationModeNotifier(
    this._sessionManager, {
    DateTime Function()? now,
  })  : _now = now ?? DateTime.now,
        super(null) {
    _load();
  }

  void _load() {
    final raw = _sessionManager.getRaw(irritationModeStorageKey);
    if (raw == null) return;
    try {
      final parsed = IrritationMode.tryFromStorageJsonString(raw);
      if (parsed == null) {
        _sessionManager.preserveCorruptValue(
          name: 'irritation_mode',
          rawValue: raw,
        );
        return;
      }
      if (parsed.isExpiredOn(_now())) {
        _clearStoredQuietly();
        return;
      }
      state = parsed;
    } catch (e) {
      AppLogger.logWarning(
        'Error loading irritation mode: $e',
        tag: 'IrritationModeNotifier',
      );
      _sessionManager.preserveCorruptValue(
        name: 'irritation_mode',
        rawValue: raw,
      );
    }
  }

  void _clearStoredQuietly() {
    _sessionManager
        .deleteStoredBuiltInType(irritationModeStorageKey)
        .catchError((Object e) {
      AppLogger.logWarning(
        'Error clearing expired irritation mode: $e',
        tag: 'IrritationModeNotifier',
      );
    });
  }

  Future<void> _persist(IrritationMode mode) async {
    await _sessionManager.storeObject<IrritationMode>(
      irritationModeStorageKey,
      mode,
      (obj) => obj.toJson(),
    );
  }

  /// Starts (or replaces) Irritation Mode from today for [days] inclusive days.
  /// Persists before mutating state so failed saves keep prior state intact.
  Future<bool> start({
    required IrritationSeverity severity,
    required int days,
    bool gentleRestart = true,
    DateTime? now,
  }) async {
    final today = now ?? _now();
    final next = IrritationMode.start(
      today: today,
      severity: severity,
      days: days,
      gentleRestart: gentleRestart,
    );
    try {
      await _persist(next);
      state = next;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting irritation mode: $e',
        tag: 'IrritationModeNotifier',
      );
      return false;
    }
  }

  /// Ends the active mode or its gentle restart window early.
  Future<bool> endEarly() async {
    final current = state;
    if (current == null || current.endedEarly) return true;
    final next = current.copyWith(endedEarly: true);
    try {
      await _persist(next);
      state = next;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error ending irritation mode early: $e',
        tag: 'IrritationModeNotifier',
      );
      return false;
    }
  }

  /// Clears expired mode state when the local date passes `effectiveEndDate`.
  Future<void> clearExpiredIfNeeded({DateTime? now}) async {
    final current = state;
    if (current == null) return;
    if (!current.isExpiredOn(now ?? _now())) return;
    state = null;
    await _sessionManager
        .deleteStoredBuiltInType(irritationModeStorageKey)
        .catchError((Object e) {
      AppLogger.logWarning(
        'Error clearing expired irritation mode: $e',
        tag: 'IrritationModeNotifier',
      );
    });
  }
}
