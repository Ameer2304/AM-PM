import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/history_calendar.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';

/// Pure Dart formatter that exports daily routine history as UTF-8 CSV
/// containing only calendar dates and completion status (no product names,
/// notes, or personal data).
class HistoryCsvFormatter {
  const HistoryCsvFormatter._();

  static const String header = 'date,morning,night,status';

  /// Formats one CSV row per calendar day from the first logged day up to and
  /// including [today]. Returns header-only CSV when there are no logs on or
  /// before [today].
  static String format({
    required Map<String, DailyLogRecord> logs,
    required Set<String> pausedDates,
    Map<String, DaySlotOverrides> dayOverrides = const {},
    required DateTime today,
  }) {
    final todayDate = DateTime(today.year, today.month, today.day);
    final firstLogged = HistoryCalendarBuilder.firstLoggedDate(logs, todayDate);
    final buffer = StringBuffer('$header\n');
    if (firstLogged == null) {
      return buffer.toString();
    }

    final skippedDates = DayOverrideCodec.fullySkippedDates(dayOverrides);
    var cursor = firstLogged;
    while (!cursor.isAfter(todayDate)) {
      final key = StreakCalculator.dateKey(cursor);
      final record = logs[key];
      final override = dayOverrides[key];
      final morning = _slotStatus(
        record: record,
        checkedIds: record?.amCheckedIds ?? const {},
        isSkipped: override?.isMorningSkipped == true,
      );
      final night = _slotStatus(
        record: record,
        checkedIds: record?.pmCheckedIds ?? const {},
        isSkipped: override?.isNightSkipped == true,
      );
      final status = HistoryCalendarBuilder.dayStatus(
        date: cursor,
        today: todayDate,
        firstLogged: firstLogged,
        record: record,
        isPaused: pausedDates.contains(key),
        isSkippedByUser: skippedDates.contains(key),
      ).name;

      buffer.writeln(
        '${quoteFieldIfNeeded(key)},'
        '${quoteFieldIfNeeded(morning)},'
        '${quoteFieldIfNeeded(night)},'
        '${quoteFieldIfNeeded(status)}',
      );
      cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
    }

    return buffer.toString();
  }

  static String _slotStatus({
    required DailyLogRecord? record,
    required Set<int> checkedIds,
    required bool isSkipped,
  }) {
    if (isSkipped) return 'skipped';
    if (record != null && (record.done || checkedIds.isNotEmpty)) {
      return 'done';
    }
    return 'missing';
  }

  /// Quotes [value] per RFC 4180 only when it contains a comma, quote, or
  /// newline character.
  static String quoteFieldIfNeeded(String value) {
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
