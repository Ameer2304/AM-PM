import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/history_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HistoryCalendarBuilder', () {
    test('detects empty history when logs are empty or have no activity', () {
      final today = DateTime(2026, 12, 2);
      expect(HistoryCalendarBuilder.hasAnyHistory(const {}, today), isFalse);
      expect(
        HistoryCalendarBuilder.hasAnyHistory(
          {'2026-12-01': const DailyLogRecord()},
          today,
        ),
        isFalse,
      );
      expect(
        HistoryCalendarBuilder.hasAnyHistory(
          {
            '2026-12-01': const DailyLogRecord(amCheckedIds: {1}),
          },
          today,
        ),
        isTrue,
      );
    });

    test('classifies all five day statuses, today, and future days', () {
      final today = DateTime(2026, 11, 10);
      final logs = <String, DailyLogRecord>{
        // First logged day: Nov 3 (done)
        '2026-11-03': const DailyLogRecord(
          amCheckedIds: {1, 2},
          pmCheckedIds: {1, 3},
          done: true,
        ),
        // Nov 4: partial (only morning checked)
        '2026-11-04': const DailyLogRecord(
          amCheckedIds: {1, 2},
          pmCheckedIds: {},
          done: false,
        ),
        // Nov 5: missed (no record, after firstLoggedDate)
        // Nov 6: paused
        // Nov 7: both done and paused -> done takes precedence, isPaused true
        '2026-11-07': const DailyLogRecord(
          amCheckedIds: {1},
          pmCheckedIds: {2},
          done: true,
        ),
        // Nov 8, 9: missed
        // Nov 10 (today): no activity yet -> empty (not missed)
        // Nov 11 (future): ignored even if present
        '2026-11-11': const DailyLogRecord(done: true),
      };
      final paused = {'2026-11-06', '2026-11-07'};

      final month = HistoryCalendarBuilder.buildMonth(
        year: 2026,
        month: 11,
        logs: logs,
        pausedDates: paused,
        today: today,
      );

      HistoryDayCell day(int d) => month.days[d - 1];

      // Before first logged day -> empty
      expect(day(1).status, HistoryDayStatus.empty);
      expect(day(2).status, HistoryDayStatus.empty);

      // First logged day -> done
      expect(day(3).status, HistoryDayStatus.done);
      expect(day(3).isPaused, isFalse);

      // Partial
      expect(day(4).status, HistoryDayStatus.partial);

      // Missed
      expect(day(5).status, HistoryDayStatus.missed);

      // Paused
      expect(day(6).status, HistoryDayStatus.paused);
      expect(day(6).isPaused, isTrue);

      // Done + paused -> Done status, isPaused preserved for detail sheet
      expect(day(7).status, HistoryDayStatus.done);
      expect(day(7).isPaused, isTrue);

      // Missed
      expect(day(8).status, HistoryDayStatus.missed);
      expect(day(9).status, HistoryDayStatus.missed);

      // Today unfinished -> empty + isToday
      expect(day(10).status, HistoryDayStatus.empty);
      expect(day(10).isToday, isTrue);
      expect(day(10).isFuture, isFalse);

      // Future day -> empty + isFuture + record stripped
      expect(day(11).status, HistoryDayStatus.empty);
      expect(day(11).isFuture, isTrue);
      expect(day(11).record, isNull);

      // Month stats for current month: 2 done out of 10 elapsed days
      expect(month.stats.doneDays, 2);
      expect(month.stats.totalDays, 10);
    });

    test('computes Monday-first leading empty cells accurately', () {
      final today = DateTime(2026, 12, 2);

      // June 2026 starts on Monday -> 0 leading empty cells
      final june = HistoryCalendarBuilder.buildMonth(
        year: 2026,
        month: 6,
        logs: const {},
        pausedDates: const {},
        today: today,
      );
      expect(june.leadingEmptyCells, 0);
      expect(june.days.length, 30);

      // November 2026 starts on Sunday -> 6 leading empty cells
      final nov = HistoryCalendarBuilder.buildMonth(
        year: 2026,
        month: 11,
        logs: const {},
        pausedDates: const {},
        today: today,
      );
      expect(nov.leadingEmptyCells, 6);
      expect(nov.days.length, 30);

      // December 2026 starts on Tuesday -> 1 leading empty cell
      final dec = HistoryCalendarBuilder.buildMonth(
        year: 2026,
        month: 12,
        logs: const {},
        pausedDates: const {},
        today: today,
      );
      expect(dec.leadingEmptyCells, 1);
      expect(dec.days.length, 31);
    });

    test('computes month stats for past, current, and future months', () {
      final today = DateTime(2026, 12, 2);
      final logs = <String, DailyLogRecord>{
        '2026-11-28': const DailyLogRecord(done: true),
        '2026-11-29': const DailyLogRecord(done: true),
        '2026-11-30': const DailyLogRecord(amCheckedIds: {1}, done: false),
        '2026-12-01': const DailyLogRecord(done: true),
        '2026-12-02': const DailyLogRecord(done: true),
      };

      final nov = HistoryCalendarBuilder.buildMonth(
        year: 2026,
        month: 11,
        logs: logs,
        pausedDates: const {},
        today: today,
      );
      expect(nov.stats.doneDays, 2);
      expect(nov.stats.totalDays, 30);

      final dec = HistoryCalendarBuilder.buildMonth(
        year: 2026,
        month: 12,
        logs: logs,
        pausedDates: const {},
        today: today,
      );
      expect(dec.stats.doneDays, 2);
      expect(dec.stats.totalDays, 2);

      final jan = HistoryCalendarBuilder.buildMonth(
        year: 2027,
        month: 1,
        logs: logs,
        pausedDates: const {},
        today: today,
      );
      expect(jan.stats.doneDays, 0);
      expect(jan.stats.totalDays, 0);
    });
  });
}
