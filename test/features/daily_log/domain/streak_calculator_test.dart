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

  group('StreakCalculator.longestStreak', () {
    test('returns 0 when empty or only skipped dates exist', () {
      final today = DateTime(2026, 12, 2);
      expect(StreakCalculator.longestStreak(<String>{}, today), 0);
      expect(
        StreakCalculator.longestStreak(
          <String>{},
          today,
          skippedDates: {'2026-12-01', '2026-12-02'},
        ),
        0,
      );
    });

    test('returns 1 for a single completed day', () {
      expect(
        StreakCalculator.longestStreak({'2026-11-10'}, DateTime(2026, 12, 2)),
        1,
      );
    });

    test('returns best past run when it is longer than current streak', () {
      final today = DateTime(2026, 12, 2);
      final doneDates = {
        // Past 5-day run
        '2026-10-10',
        '2026-10-11',
        '2026-10-12',
        '2026-10-13',
        '2026-10-14',
        // Gap -> current 2-day run
        '2026-12-01',
        '2026-12-02',
      };
      expect(StreakCalculator.current(doneDates, today), 2);
      expect(StreakCalculator.longestStreak(doneDates, today), 5);
    });

    test('paused days inside a run bridge it without adding to count', () {
      final today = DateTime(2026, 12, 2);
      final doneDates = {
        '2026-11-01',
        '2026-11-02',
        // 3 and 4 paused
        '2026-11-05',
        '2026-11-06',
        // 7 missed (gap)
        '2026-11-08',
      };
      final skippedDates = {'2026-11-03', '2026-11-04'};
      expect(
        StreakCalculator.longestStreak(
          doneDates,
          today,
          skippedDates: skippedDates,
        ),
        4,
      );
    });

    test('day that is both done and paused counts as done', () {
      final today = DateTime(2026, 12, 2);
      expect(
        StreakCalculator.longestStreak(
          {'2026-11-10', '2026-11-11', '2026-11-12'},
          today,
          skippedDates: {'2026-11-11'},
        ),
        3,
      );
    });

    test('today unfinished does not break a run ending yesterday', () {
      final today = DateTime(2026, 12, 2);
      final doneDates = {'2026-11-29', '2026-11-30', '2026-12-01'};
      expect(StreakCalculator.current(doneDates, today), 3);
      expect(StreakCalculator.longestStreak(doneDates, today), 3);
    });

    test('crosses month, leap-year, and year boundaries accurately', () {
      // Leap year Feb -> Mar
      expect(
        StreakCalculator.longestStreak(
          {'2024-02-28', '2024-02-29', '2024-03-01', '2024-03-02'},
          DateTime(2024, 3, 5),
        ),
        4,
      );

      // Year boundary Dec -> Jan with a paused day on Dec 31
      expect(
        StreakCalculator.longestStreak(
          {'2026-12-29', '2026-12-30', '2027-01-01', '2027-01-02'},
          DateTime(2027, 1, 10),
          skippedDates: {'2026-12-31'},
        ),
        4,
      );
    });

    test('ignores future dates and malformed keys', () {
      final today = DateTime(2026, 12, 2);
      final doneDates = {
        '2026-12-01',
        '2026-12-02',
        '2026-12-03', // future
        '2026-02-30', // invalid calendar date
        'not-a-date',
      };
      expect(StreakCalculator.longestStreak(doneDates, today), 2);
    });
  });

  group('StreakCalculator.milestoneFor', () {
    test('returns the highest reached milestone or null', () {
      const expected = {
        -5: null,
        0: null,
        6: null,
        7: 7,
        29: 7,
        30: 30,
        99: 30,
        100: 100,
        1000: 100,
      };
      expected.forEach((streak, milestone) {
        expect(StreakCalculator.milestoneFor(streak), milestone, reason: '$streak');
      });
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
