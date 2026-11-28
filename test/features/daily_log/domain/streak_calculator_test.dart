import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StreakCalculator.current', () {
    test('returns 0 when there are no done days', () {
      final today = DateTime(2026, 11, 28);
      expect(StreakCalculator.current(<String>{}, today), 0);
    });

    test('returns 1 when only today is done', () {
      final today = DateTime(2026, 11, 28, 15, 30);
      expect(
        StreakCalculator.current({'2026-11-28'}, today),
        1,
      );
    });

    test('counts backward from yesterday when today is not done yet', () {
      final today = DateTime(2026, 11, 28);
      final doneDates = {
        '2026-11-27',
        '2026-11-26',
        '2026-11-25',
      };
      expect(StreakCalculator.current(doneDates, today), 3);
    });

    test('a gap in the middle resets the count', () {
      final today = DateTime(2026, 11, 28);
      final doneDatesWithToday = {
        '2026-11-28',
        '2026-11-27',
        // gap on 2026-11-26
        '2026-11-25',
        '2026-11-24',
        '2026-11-23',
      };
      expect(StreakCalculator.current(doneDatesWithToday, today), 2);

      final doneDatesYesterdayMissing = {
        // today (28) and yesterday (27) both missing
        '2026-11-26',
        '2026-11-25',
      };
      expect(StreakCalculator.current(doneDatesYesterdayMissing, today), 0);
    });

    test('counts accurately across month and year boundaries', () {
      // Non-leap February -> March boundary
      expect(
        StreakCalculator.current(
          {'2026-03-02', '2026-03-01', '2026-02-28', '2026-02-27'},
          DateTime(2026, 3, 2),
        ),
        4,
      );

      // Leap year February -> March boundary
      expect(
        StreakCalculator.current(
          {'2024-03-01', '2024-02-29', '2024-02-28'},
          DateTime(2024, 3, 1),
        ),
        3,
      );

      // Year boundary (Dec -> Jan)
      expect(
        StreakCalculator.current(
          {'2027-01-02', '2027-01-01', '2026-12-31', '2026-12-30'},
          DateTime(2027, 1, 2),
        ),
        4,
      );
    });

    test('counts a long run of 40 consecutive days', () {
      final today = DateTime(2026, 11, 28);
      final doneDates = <String>{
        for (var i = 0; i < 40; i++)
          StreakCalculator.dateKey(
            DateTime(today.year, today.month, today.day - i),
          ),
      };
      expect(StreakCalculator.current(doneDates, today), 40);
    });

    test('skipped dates neither count toward nor break the streak', () {
      final today = DateTime(2026, 11, 28);
      final doneDates = {
        '2026-11-28',
        // 27 and 26 skipped (paused)
        '2026-11-25',
        '2026-11-24',
      };
      final skippedDates = {
        '2026-11-27',
        '2026-11-26',
      };
      expect(
        StreakCalculator.current(
          doneDates,
          today,
          skippedDates: skippedDates,
        ),
        3,
      );
    });

    test('today skipped preserves streak from before the pause', () {
      final today = DateTime(2026, 11, 28);
      final doneDates = {
        '2026-11-25',
        '2026-11-24',
      };
      final skippedDates = {
        '2026-11-28',
        '2026-11-27',
        '2026-11-26',
      };
      expect(
        StreakCalculator.current(
          doneDates,
          today,
          skippedDates: skippedDates,
        ),
        2,
      );
    });

    test('a day that is both done and skipped still counts as done', () {
      final today = DateTime(2026, 11, 28);
      expect(
        StreakCalculator.current(
          {'2026-11-28', '2026-11-27'},
          today,
          skippedDates: {'2026-11-28'},
        ),
        2,
      );
    });

    test('only skipped dates with no done days returns 0', () {
      final today = DateTime(2026, 11, 28);
      expect(
        StreakCalculator.current(
          <String>{},
          today,
          skippedDates: {'2026-11-28', '2026-11-27'},
        ),
        0,
      );
    });

    test('unskipped gap still breaks the streak even with other skipped days', () {
      final today = DateTime(2026, 11, 28);
      final doneDates = {
        '2026-11-28',
        // 27 skipped
        // 26 missing (not skipped -> breaks streak)
        '2026-11-25',
      };
      expect(
        StreakCalculator.current(
          doneDates,
          today,
          skippedDates: {'2026-11-27'},
        ),
        1,
      );
    });
  });

  group('DailyLogRecord', () {
    test('computeDone requires every non-empty section to be fully checked', () {
      expect(
        DailyLogRecord.computeDone(
          amPlanIds: const [],
          pmPlanIds: const [],
          amCheckedIds: const {},
          pmCheckedIds: const {},
        ),
        isFalse,
      );

      expect(
        DailyLogRecord.computeDone(
          amPlanIds: const [1, 2],
          pmPlanIds: const [],
          amCheckedIds: const {1, 2},
          pmCheckedIds: const {},
        ),
        isTrue,
      );

      expect(
        DailyLogRecord.computeDone(
          amPlanIds: const [1, 2],
          pmPlanIds: const [1, 3],
          amCheckedIds: const {1, 2, 999}, // extra deleted id ignored
          pmCheckedIds: const {1},
        ),
        isFalse,
      );

      expect(
        DailyLogRecord.computeDone(
          amPlanIds: const [1, 2],
          pmPlanIds: const [1, 3],
          amCheckedIds: const {1, 2, 999},
          pmCheckedIds: const {1, 3},
        ),
        isTrue,
      );
    });

    test('round-trips JSON cleanly', () {
      const record = DailyLogRecord(
        amCheckedIds: {3, 1},
        pmCheckedIds: {2},
        done: true,
      );
      final decoded = DailyLogRecord.fromJson(record.toJson());
      expect(decoded.amCheckedIds, {1, 3});
      expect(decoded.pmCheckedIds, {2});
      expect(decoded.done, isTrue);
    });
  });
}
