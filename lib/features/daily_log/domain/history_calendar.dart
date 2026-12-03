import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';

/// Visual and semantic status of a single day on the History calendar.
enum HistoryDayStatus {
  done,
  partial,
  missed,
  paused,
  empty,
}

/// One calendar day cell in a rendered History month.
class HistoryDayCell {
  final DateTime date;
  final String dateKey;
  final HistoryDayStatus status;
  final bool isToday;
  final bool isFuture;
  final bool isPaused;
  final bool isSkippedByUser;
  final DailyLogRecord? record;

  const HistoryDayCell({
    required this.date,
    required this.dateKey,
    required this.status,
    required this.isToday,
    required this.isFuture,
    required this.isPaused,
    this.isSkippedByUser = false,
    this.record,
  });
}

/// Summary counts for a displayed History month.
class HistoryMonthStats {
  final int doneDays;
  final int totalDays;

  const HistoryMonthStats({
    required this.doneDays,
    required this.totalDays,
  });
}

/// Full view model for a Monday-first calendar month.
class HistoryMonthData {
  final int year;
  final int month;
  final int leadingEmptyCells;
  final List<HistoryDayCell> days;
  final HistoryMonthStats stats;
  final DateTime? firstLoggedDate;

  const HistoryMonthData({
    required this.year,
    required this.month,
    required this.leadingEmptyCells,
    required this.days,
    required this.stats,
    required this.firstLoggedDate,
  });
}

/// Pure Dart builder that projects in-memory daily logs onto a calendar month.
class HistoryCalendarBuilder {
  const HistoryCalendarBuilder._();

  static bool _hasActivity(DailyLogRecord record) =>
      record.done ||
      record.amCheckedIds.isNotEmpty ||
      record.pmCheckedIds.isNotEmpty;

  /// Returns the earliest local calendar date with any logged activity on or
  /// before [today], or null if there is no logged history yet.
  static DateTime? firstLoggedDate(
    Map<String, DailyLogRecord> logs,
    DateTime today,
  ) {
    final todayDate = DateTime(today.year, today.month, today.day);
    DateTime? earliest;
    for (final entry in logs.entries) {
      if (!_hasActivity(entry.value)) continue;
      final parsed = StreakCalculator.parseDateKey(entry.key);
      if (parsed == null || parsed.isAfter(todayDate)) continue;
      if (earliest == null || parsed.isBefore(earliest)) {
        earliest = parsed;
      }
    }
    return earliest;
  }

  /// Returns true when at least one day on or before [today] has logged data
  /// or was fully skipped by the user.
  static bool hasAnyHistory(
    Map<String, DailyLogRecord> logs,
    DateTime today, {
    Set<String> skippedDates = const {},
  }) {
    if (firstLoggedDate(logs, today) != null) return true;
    final todayDate = DateTime(today.year, today.month, today.day);
    for (final key in skippedDates) {
      final parsed = StreakCalculator.parseDateKey(key);
      if (parsed != null && !parsed.isAfter(todayDate)) {
        return true;
      }
    }
    return false;
  }

  /// Computes the calendar status for a single local calendar [date] using the
  /// same precedence rules across the History calendar and CSV export.
  static HistoryDayStatus dayStatus({
    required DateTime date,
    required DateTime today,
    required DateTime? firstLogged,
    required DailyLogRecord? record,
    required bool isPaused,
    required bool isSkippedByUser,
  }) {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final todayDate = DateTime(today.year, today.month, today.day);
    if (normalizedDate.isAfter(todayDate)) {
      return HistoryDayStatus.empty;
    }
    if (record != null && record.done) {
      // Done takes precedence over paused/skipped, matching StreakCalculator.
      return HistoryDayStatus.done;
    }
    if (isPaused || isSkippedByUser) {
      return HistoryDayStatus.paused;
    }
    if (record != null && _hasActivity(record)) {
      return HistoryDayStatus.partial;
    }
    if (firstLogged != null &&
        normalizedDate.isAfter(firstLogged) &&
        normalizedDate.isBefore(todayDate)) {
      return HistoryDayStatus.missed;
    }
    return HistoryDayStatus.empty;
  }

  /// Builds Monday-first calendar cells and monthly completion stats for
  /// [year]/[month] using the in-memory [logs], [pausedDates], and
  /// user-skipped [skippedDates].
  static HistoryMonthData buildMonth({
    required int year,
    required int month,
    required Map<String, DailyLogRecord> logs,
    required Set<String> pausedDates,
    required DateTime today,
    Set<String> skippedDates = const {},
  }) {
    final todayDate = DateTime(today.year, today.month, today.day);
    final firstLogged = firstLoggedDate(logs, todayDate);
    final firstOfMonth = DateTime(year, month, 1);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final leadingEmptyCells = firstOfMonth.weekday - DateTime.monday;

    final cells = <HistoryDayCell>[];
    var doneDays = 0;

    for (var day = 1; day <= daysInMonth; day++) {
      final date = DateTime(year, month, day);
      final key = StreakCalculator.dateKey(date);
      final isToday = date == todayDate;
      final isFuture = date.isAfter(todayDate);
      final isPaused = pausedDates.contains(key);
      final isSkippedByUser = skippedDates.contains(key);
      final record = logs[key];

      final status = dayStatus(
        date: date,
        today: todayDate,
        firstLogged: firstLogged,
        record: record,
        isPaused: isPaused,
        isSkippedByUser: isSkippedByUser,
      );
      if (status == HistoryDayStatus.done) {
        doneDays++;
      }

      cells.add(
        HistoryDayCell(
          date: date,
          dateKey: key,
          status: status,
          isToday: isToday,
          isFuture: isFuture,
          isPaused: isPaused,
          isSkippedByUser: isSkippedByUser,
          record: isFuture ? null : record,
        ),
      );
    }

    final currentMonthStart = DateTime(todayDate.year, todayDate.month, 1);
    final int totalDays;
    if (firstOfMonth.isAfter(currentMonthStart)) {
      totalDays = 0;
    } else if (firstOfMonth == currentMonthStart) {
      totalDays = todayDate.day;
    } else {
      totalDays = daysInMonth;
    }

    return HistoryMonthData(
      year: year,
      month: month,
      leadingEmptyCells: leadingEmptyCells,
      days: cells,
      stats: HistoryMonthStats(doneDays: doneDays, totalDays: totalDays),
      firstLoggedDate: firstLogged,
    );
  }
}
