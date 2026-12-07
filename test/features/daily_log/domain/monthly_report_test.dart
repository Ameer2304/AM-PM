import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/monthly_report.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MonthlyReportBuilder', () {
    final cleanser = SkinCareProduct(
      id: 1,
      name: 'Gentle Cleanser',
      type: ProductType.cleanser,
      expiryDate: DateTime(2026, 12, 15), // 8 days from Dec 7
    );
    final serum = SkinCareProduct(
      id: 2,
      name: 'Niacinamide Serum',
      type: ProductType.serum,
      expiryDate: DateTime(2026, 12, 7), // expires today (0 days)
    );
    final retinol = SkinCareProduct(
      id: 3,
      name: 'Retinol Treatment',
      type: ProductType.treatment,
      expiryDate: DateTime(2027, 3, 1), // > 30 days away
    );
    final expired = SkinCareProduct(
      id: 4,
      name: 'Old Toner',
      type: ProductType.toner,
      expiryDate: DateTime(2026, 12, 6), // already expired
    );

    test('computes AM/PM counts, weekday breakdown, usage, and upcoming expiries',
        () {
      // Dec 2026: Dec 1 = Tue, Dec 2 = Wed, Dec 3 = Thu, Dec 4 = Fri,
      // Dec 5 = Sat, Dec 6 = Sun, Dec 7 = Mon.
      final today = DateTime(2026, 12, 7);
      final logs = <String, DailyLogRecord>{
        '2026-12-01': DailyLogRecord(
          amCheckedIds: {1, 2},
          pmCheckedIds: {1, 3},
          done: true,
        ),
        '2026-12-02': DailyLogRecord(
          amCheckedIds: {1},
          pmCheckedIds: const {},
          done: false,
        ),
        // Dec 3 is paused -> excluded from trackedDays and weekday totals.
        // Dec 4 is full-day skipped -> excluded from trackedDays.
        '2026-12-05': DailyLogRecord(
          amCheckedIds: {1, 2},
          pmCheckedIds: {1, 2},
          done: true,
        ),
        // Dec 8 is in the future -> ignored.
        '2026-12-08': DailyLogRecord(
          amCheckedIds: {1, 2, 3},
          pmCheckedIds: {1, 2, 3},
          done: true,
        ),
      };

      final report = MonthlyReportBuilder.build(
        year: 2026,
        month: 12,
        logs: logs,
        products: [cleanser, serum, retinol, expired],
        pausedDates: const {'2026-12-03'},
        dayOverrides: const {
          '2026-12-04': DaySlotOverrides(
            morning: SlotOverride.skipSlot,
            night: SlotOverride.skipSlot,
          ),
        },
        today: today,
      );

      // Tracked days: Dec 1, 2, 5, 6, 7 = 5 days (Dec 3 paused, Dec 4 skipped).
      expect(report.trackedDays, 5);
      expect(report.doneDays, 2);
      expect(report.morningLoggedDays, 3); // Dec 1, 2, 5
      expect(report.nightLoggedDays, 2); // Dec 1, 5

      // Weekday checks: Tue (Dec 1) 1/1, Wed (Dec 2) 0/1, Thu (Dec 3 paused) 0/0,
      // Fri (Dec 4 skipped) 0/0, Sat (Dec 5) 1/1, Sun (Dec 6) 0/1, Mon (Dec 7) 0/1.
      expect(report.byWeekday[DateTime.tuesday]!.doneDays, 1);
      expect(report.byWeekday[DateTime.tuesday]!.totalDays, 1);
      expect(report.byWeekday[DateTime.wednesday]!.doneDays, 0);
      expect(report.byWeekday[DateTime.wednesday]!.totalDays, 1);
      expect(report.byWeekday[DateTime.thursday]!.totalDays, 0);
      expect(report.byWeekday[DateTime.friday]!.totalDays, 0);
      expect(report.byWeekday[DateTime.saturday]!.doneDays, 1);
      expect(report.byWeekday[DateTime.saturday]!.totalDays, 1);

      // Usage counts: cleanser (id 1) = 5, serum (id 2) = 3, retinol (id 3) = 1.
      expect(
        report.mostUsed.map((u) => (u.productId, u.count)).toList(),
        [(1, 5), (2, 3), (3, 1)],
      );
      // Least used excludes expired product (id 4).
      expect(
        report.leastUsed.map((u) => (u.productId, u.count)).toList(),
        [(3, 1), (2, 3), (1, 5)],
      );

      // Upcoming expiries (0..30 days): serum (0d) then cleanser (8d).
      // Excludes expired (-1d) and retinol (>30d).
      expect(
        report.upcomingExpiries
            .map((e) => (e.productId, e.daysRemaining))
            .toList(),
        [(2, 0), (1, 8)],
      );
    });

    test('handles empty logs and empty shelf gracefully', () {
      final report = MonthlyReportBuilder.build(
        year: 2026,
        month: 12,
        logs: const {},
        products: const [],
        today: DateTime(2026, 12, 7),
      );
      expect(report.trackedDays, 0);
      expect(report.doneDays, 0);
      expect(report.morningLoggedDays, 0);
      expect(report.nightLoggedDays, 0);
      expect(report.mostUsed, isEmpty);
      expect(report.leastUsed, isEmpty);
      expect(report.upcomingExpiries, isEmpty);
    });

    test('ignores deleted product IDs in logs and counts 30-day boundary', () {
      final today = DateTime(2026, 12, 1);
      final day30 = SkinCareProduct(
        id: 10,
        name: 'Boundary Cream',
        expiryDate: DateTime(2026, 12, 31), // +30 days
      );
      final day31 = SkinCareProduct(
        id: 11,
        name: 'Outside Cream',
        expiryDate: DateTime(2027, 1, 1), // +31 days
      );
      final report = MonthlyReportBuilder.build(
        year: 2026,
        month: 12,
        logs: {
          '2026-12-01': DailyLogRecord(
            amCheckedIds: const {999}, // deleted product
            pmCheckedIds: const {10},
            done: true,
          ),
        },
        products: [day30, day31],
        today: today,
      );
      expect(report.mostUsed.map((u) => u.productId).toList(), [10]);
      expect(
        report.upcomingExpiries.map((e) => (e.productId, e.daysRemaining)),
        [(10, 30)],
      );
    });
  });
}
