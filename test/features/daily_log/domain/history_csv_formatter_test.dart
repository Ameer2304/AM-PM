import 'dart:convert';

import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/history_calendar.dart';
import 'package:am_pm/features/daily_log/domain/history_csv_formatter.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HistoryCsvFormatter', () {
    test('returns header-only UTF-8 CSV without BOM when there are no logs', () {
      final csv = HistoryCsvFormatter.format(
        logs: const {},
        pausedDates: const {'2026-12-01'},
        today: DateTime(2026, 12, 3),
      );

      expect(csv, 'date,morning,night,status\n');
      final bytes = utf8.encode(csv);
      // Must not start with UTF-8 BOM (EF BB BF).
      expect(bytes.take(3).toList(), isNot([0xEF, 0xBB, 0xBF]));
    });

    test('spans month boundaries with consistent newlines and calendar statuses',
        () {
      final logs = <String, DailyLogRecord>{
        '2026-01-30': const DailyLogRecord(
          amCheckedIds: {1},
          pmCheckedIds: {2},
          done: true,
        ),
        '2026-01-31': const DailyLogRecord(
          amCheckedIds: {1},
          pmCheckedIds: {},
          done: false,
        ),
        // 2026-02-01 missed
        // 2026-02-02 today (empty)
      };

      final csv = HistoryCsvFormatter.format(
        logs: logs,
        pausedDates: const {},
        today: DateTime(2026, 2, 2, 18, 30),
      );

      expect(csv.contains('\r'), isFalse);
      expect(
        csv,
        'date,morning,night,status\n'
        '2026-01-30,done,done,done\n'
        '2026-01-31,done,missing,partial\n'
        '2026-02-01,missing,missing,missed\n'
        '2026-02-02,missing,missing,empty\n',
      );
    });

    test('includes leap day 2028-02-29 across February-March boundary', () {
      final logs = <String, DailyLogRecord>{
        '2028-02-28': const DailyLogRecord(
          amCheckedIds: {1},
          pmCheckedIds: {2},
          done: true,
        ),
        '2028-02-29': const DailyLogRecord(
          amCheckedIds: {1},
          pmCheckedIds: {2},
          done: true,
        ),
        '2028-03-01': const DailyLogRecord(
          amCheckedIds: {},
          pmCheckedIds: {2},
          done: false,
        ),
      };

      final csv = HistoryCsvFormatter.format(
        logs: logs,
        pausedDates: const {},
        today: DateTime(2028, 3, 1),
      );

      expect(
        csv,
        'date,morning,night,status\n'
        '2028-02-28,done,done,done\n'
        '2028-02-29,done,done,done\n'
        '2028-03-01,missing,done,partial\n',
      );
    });

    test('handles paused days and skipped slots identically to HistoryCalendarBuilder',
        () {
      final today = DateTime(2026, 12, 7);
      final logs = <String, DailyLogRecord>{
        '2026-12-01': const DailyLogRecord(
          amCheckedIds: {1},
          pmCheckedIds: {2},
          done: true,
        ),
        // 2026-12-02 paused, no checks -> paused
        // 2026-12-03 paused, but completed -> done takes precedence
        '2026-12-03': const DailyLogRecord(
          amCheckedIds: {1},
          pmCheckedIds: {2},
          done: true,
        ),
        // 2026-12-04 morning skipped, night done -> done
        '2026-12-04': const DailyLogRecord(
          amCheckedIds: {},
          pmCheckedIds: {2},
          done: true,
        ),
        // 2026-12-05 both slots skipped -> paused
        // 2026-12-06 night skipped, morning logged -> partial
        '2026-12-06': const DailyLogRecord(
          amCheckedIds: {1},
          pmCheckedIds: {},
          done: false,
        ),
        // 2026-12-07 today, night skipped only -> empty
      };
      const pausedDates = {'2026-12-02', '2026-12-03'};
      const dayOverrides = <String, DaySlotOverrides>{
        '2026-12-04': DaySlotOverrides(morning: SlotOverride.skipSlot),
        '2026-12-05': DaySlotOverrides(
          morning: SlotOverride.skipSlot,
          night: SlotOverride.skipSlot,
        ),
        '2026-12-06': DaySlotOverrides(night: SlotOverride.skipSlot),
        '2026-12-07': DaySlotOverrides(night: SlotOverride.skipSlot),
      };

      final csv = HistoryCsvFormatter.format(
        logs: logs,
        pausedDates: pausedDates,
        dayOverrides: dayOverrides,
        today: today,
      );

      expect(
        csv,
        'date,morning,night,status\n'
        '2026-12-01,done,done,done\n'
        '2026-12-02,missing,missing,paused\n'
        '2026-12-03,done,done,done\n'
        '2026-12-04,skipped,done,done\n'
        '2026-12-05,skipped,skipped,paused\n'
        '2026-12-06,done,skipped,partial\n'
        '2026-12-07,missing,skipped,empty\n',
      );

      // Cross-check every row status against HistoryCalendarBuilder.buildMonth.
      final month = HistoryCalendarBuilder.buildMonth(
        year: 2026,
        month: 12,
        logs: logs,
        pausedDates: pausedDates,
        skippedDates: DayOverrideCodec.fullySkippedDates(dayOverrides),
        today: today,
      );
      final statusByDate = {
        for (final cell in month.days) cell.dateKey: cell.status.name,
      };
      final lines = csv.trim().split('\n').skip(1);
      for (final line in lines) {
        final cols = line.split(',');
        expect(cols.length, 4);
        expect(cols[3], statusByDate[cols[0]]);
      }
    });

    test('quotes CSV fields only when needed', () {
      expect(HistoryCsvFormatter.quoteFieldIfNeeded('done'), 'done');
      expect(HistoryCsvFormatter.quoteFieldIfNeeded('a,b'), '"a,b"');
      expect(HistoryCsvFormatter.quoteFieldIfNeeded('a"b'), '"a""b"');
      expect(HistoryCsvFormatter.quoteFieldIfNeeded('a\nb'), '"a\nb"');
    });
  });
}
