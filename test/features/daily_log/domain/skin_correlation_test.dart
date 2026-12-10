import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/skin_correlation.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SkinCorrelationAnalyzer (AMPM-083)', () {
    final cleanser = SkinCareProduct(id: 1, name: 'Gentle Cleanser');
    final retinol = SkinCareProduct(id: 2, name: 'Retinol Serum');

    test('returns empty list for empty logs, empty products, or untagged logs', () {
      expect(
        SkinCorrelationAnalyzer.analyze(
          logs: const {},
          products: [cleanser],
        ),
        isEmpty,
      );
      expect(
        SkinCorrelationAnalyzer.analyze(
          logs: const {
            '2026-12-09': DailyLogRecord(
              amCheckedIds: {1},
              skinCheckIn: {'Calm'},
            ),
          },
          products: const [],
        ),
        isEmpty,
      );
      expect(
        SkinCorrelationAnalyzer.analyze(
          logs: const {
            '2026-12-09': DailyLogRecord(amCheckedIds: {1}, done: true),
          },
          products: [cleanser],
        ),
        isEmpty,
      );
    });

    test('counts preceding products within lookback window for small samples with descriptive disclaimer', () {
      expect(SkinCorrelationAnalyzer.disclaimer, contains('Observation, not proof'));
      expect(SkinCorrelationAnalyzer.disclaimer, contains('not medical advice'));

      final logs = <String, DailyLogRecord>{
        '2026-12-06': const DailyLogRecord(
          pmCheckedIds: {1, 2},
          done: true,
        ),
        '2026-12-07': const DailyLogRecord(
          amCheckedIds: {1},
          skinCheckIn: {'Irritated'},
        ),
        // Gap on Dec 8 -> Dec 6 is outside lookbackDays=1 for Dec 9.
        '2026-12-09': const DailyLogRecord(
          amCheckedIds: {1, 999}, // 999 is deleted/missing from shelf
          skinCheckIn: {'Irritated'},
        ),
      };

      final summaries = SkinCorrelationAnalyzer.analyze(
        logs: logs,
        products: [cleanser, retinol],
        lookbackDays: 1,
      );

      expect(summaries.length, 1);
      final irritated = summaries.first;
      expect(irritated.tag, 'Irritated');
      expect(irritated.taggedDays, 2);
      expect(irritated.topProducts.length, 2);
      expect(irritated.topProducts[0].productName, 'Gentle Cleanser');
      expect(irritated.topProducts[0].precedingCount, 2);
      expect(irritated.topProducts[0].rate, 1.0);
      expect(irritated.topProducts[1].productName, 'Retinol Serum');
      expect(irritated.topProducts[1].precedingCount, 1);
      expect(irritated.topProducts[1].rate, 0.5);
    });
  });
}
