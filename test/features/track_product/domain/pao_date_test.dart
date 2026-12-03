import 'package:am_pm/features/track_product/domain/pao_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('addMonthsClamped', () {
    test('exposes standard PAO month choices', () {
      expect(paoMonthChoices, [3, 6, 12, 18, 24, 36]);
    });

    test('clamps month-end dates to the last day of shorter months', () {
      expect(
        addMonthsClamped(DateTime(2026, 1, 31), 1),
        DateTime(2026, 2, 28),
      );
      expect(
        addMonthsClamped(DateTime(2026, 1, 31), 3),
        DateTime(2026, 4, 30),
      );
      expect(
        addMonthsClamped(DateTime(2026, 5, 31), 6),
        DateTime(2026, 11, 30),
      );
      expect(
        addMonthsClamped(DateTime(2026, 8, 31), 6),
        DateTime(2027, 2, 28),
      );
      expect(
        addMonthsClamped(DateTime(2026, 3, 15), 6),
        DateTime(2026, 9, 15),
      );
    });

    test('handles leap years accurately', () {
      expect(
        addMonthsClamped(DateTime(2028, 1, 31), 1),
        DateTime(2028, 2, 29),
      );
      expect(
        addMonthsClamped(DateTime(2027, 8, 31), 6),
        DateTime(2028, 2, 29),
      );
      expect(
        addMonthsClamped(DateTime(2028, 2, 29), 12),
        DateTime(2029, 2, 28),
      );
      expect(
        addMonthsClamped(DateTime(2028, 2, 29), 24),
        DateTime(2030, 2, 28),
      );
      expect(
        addMonthsClamped(DateTime(2028, 2, 29), 36),
        DateTime(2031, 2, 28),
      );
    });

    test('handles December year rollovers', () {
      expect(
        addMonthsClamped(DateTime(2026, 12, 31), 3),
        DateTime(2027, 3, 31),
      );
      expect(
        addMonthsClamped(DateTime(2026, 11, 30), 3),
        DateTime(2027, 2, 28),
      );
      expect(
        addMonthsClamped(DateTime(2026, 12, 15), 18),
        DateTime(2028, 6, 15),
      );
    });

    test('adds 36 months cleanly', () {
      expect(
        addMonthsClamped(DateTime(2026, 3, 15), 36),
        DateTime(2029, 3, 15),
      );
      expect(
        addMonthsClamped(DateTime(2026, 1, 31), 36),
        DateTime(2029, 1, 31),
      );
    });

    test('strips time-of-day components to midnight local date', () {
      final result = addMonthsClamped(
        DateTime(2026, 1, 31, 23, 59, 58, 123, 456),
        1,
      );
      expect(result, DateTime(2026, 2, 28));
      expect(result.hour, 0);
      expect(result.minute, 0);
      expect(result.second, 0);
      expect(result.millisecond, 0);
      expect(result.microsecond, 0);
      expect(result.isUtc, isFalse);

      final fromUtc = addMonthsClamped(DateTime.utc(2028, 1, 31, 14, 30), 1);
      expect(fromUtc, DateTime(2028, 2, 29));
      expect(fromUtc.isUtc, isFalse);
    });
  });
}
