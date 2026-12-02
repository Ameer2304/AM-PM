import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

const String dailyLogStorageKey = 'am_pm_daily_logs';

final dailyLogProvider =
    StateNotifierProvider<DailyLogNotifier, Map<String, DailyLogRecord>>((ref) {
  final sessionManager = ref.read(sessionManagerProvider);
  return DailyLogNotifier(sessionManager);
});

class DailyLogNotifier extends StateNotifier<Map<String, DailyLogRecord>> {
  final SessionManager _sessionManager;

  DailyLogNotifier(this._sessionManager) : super(const {}) {
    _load();
  }

  /// Parses the persisted JSON object stored under [dailyLogStorageKey].
  static Map<String, DailyLogRecord> parseLogsMap(Map<String, dynamic> json) {
    final records = <String, DailyLogRecord>{};
    for (final entry in json.entries) {
      if (entry.value is Map<String, dynamic>) {
        records[entry.key] = DailyLogRecord.fromJson(
          entry.value as Map<String, dynamic>,
        );
      } else if (entry.value is Map) {
        records[entry.key] = DailyLogRecord.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
        );
      }
    }
    return records;
  }

  Map<String, DailyLogRecord> _readFromStorage() {
    try {
      final loaded = _sessionManager.getCachedObject<Map<String, DailyLogRecord>>(
        dailyLogStorageKey,
        parseLogsMap,
      );
      if (loaded != null) {
        return Map<String, DailyLogRecord>.unmodifiable(loaded);
      }
    } catch (e) {
      AppLogger.logWarning(
        'Error loading daily logs: $e',
        tag: 'DailyLogNotifier',
      );
    }
    return const {};
  }

  void _load() {
    final loaded = _readFromStorage();
    if (loaded.isNotEmpty) {
      state = loaded;
    }
  }

  Future<void> toggleStep({
    required DateTime date,
    required bool isMorning,
    required int productId,
    required DayRoutine dayRoutine,
  }) async {
    final latest = _readFromStorage();
    final dateKey = StreakCalculator.dateKey(date);
    final current = latest[dateKey] ?? const DailyLogRecord();

    final amPlanIds = dayRoutine.am.map((step) => step.product.id).toSet();
    final pmPlanIds = dayRoutine.pm.map((step) => step.product.id).toSet();

    // Only keep IDs that belong to today's plan; deleted/removed IDs are ignored.
    final nextAm = current.amCheckedIds.intersection(amPlanIds);
    final nextPm = current.pmCheckedIds.intersection(pmPlanIds);

    final targetSet = isMorning ? nextAm : nextPm;
    final allowedIds = isMorning ? amPlanIds : pmPlanIds;
    if (!allowedIds.contains(productId)) {
      return;
    }

    if (targetSet.contains(productId)) {
      targetSet.remove(productId);
    } else {
      targetSet.add(productId);
    }

    final done = DailyLogRecord.computeDone(
      amPlanIds: amPlanIds,
      pmPlanIds: pmPlanIds,
      amCheckedIds: nextAm,
      pmCheckedIds: nextPm,
    );

    final updated = Map<String, DailyLogRecord>.from(latest);
    updated[dateKey] = DailyLogRecord(
      amCheckedIds: Set<int>.unmodifiable(nextAm),
      pmCheckedIds: Set<int>.unmodifiable(nextPm),
      done: done,
    );

    state = Map<String, DailyLogRecord>.unmodifiable(updated);
    await _persist(updated);
  }

  /// Marks every planned step in [slot] complete for [date], re-reading Hive
  /// first so concurrent writes never clobber existing log entries.
  Future<void> markSlotDone({
    required DateTime date,
    required WidgetSlot slot,
    required DayRoutine dayRoutine,
  }) async {
    final latest = _readFromStorage();
    final updated = WidgetSummaryBuilder.markSlotDone(
      logs: latest,
      date: date,
      slot: slot,
      dayRoutine: dayRoutine,
    );
    if (identical(updated, latest)) {
      return;
    }
    state = updated;
    await _persist(updated);
  }

  Future<void> _persist(Map<String, DailyLogRecord> records) async {
    try {
      await _sessionManager.storeObject<Map<String, DailyLogRecord>>(
        dailyLogStorageKey,
        records,
        (map) => {
          for (final entry in map.entries) entry.key: entry.value.toJson(),
        },
      );
    } catch (e) {
      AppLogger.logWarning(
        'Error persisting daily logs: $e',
        tag: 'DailyLogNotifier',
      );
    }
  }
}
