import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Descriptive count of how often a product was logged in the days preceding
/// a skin check-in tag (`AMPM-083`). Observation only — never medical proof.
class ProductTagObservation {
  final int productId;
  final String productName;
  final int precedingCount;
  final int totalTagDays;

  const ProductTagObservation({
    required this.productId,
    required this.productName,
    required this.precedingCount,
    required this.totalTagDays,
  });

  double get rate => totalTagDays == 0 ? 0.0 : precedingCount / totalTagDays;
}

/// Descriptive summary for one skin check-in tag (`AMPM-083`).
class TagCorrelationSummary {
  final String tag;
  final int taggedDays;
  final List<ProductTagObservation> topProducts;

  const TagCorrelationSummary({
    required this.tag,
    required this.taggedDays,
    required this.topProducts,
  });
}

/// Pure-Dart descriptive correlation analyzer linking skin check-ins with
/// products logged in the preceding [lookbackDays] (`AMPM-083`).
class SkinCorrelationAnalyzer {
  static const String disclaimer =
      'Observation, not proof — these counts only show products logged in the preceding days. They do not prove cause and effect and are not medical advice.';

  static List<TagCorrelationSummary> analyze({
    required Map<String, DailyLogRecord> logs,
    required List<SkinCareProduct> products,
    int lookbackDays = 2,
    int maxProductsPerTag = 5,
  }) {
    if (logs.isEmpty || products.isEmpty) return const [];
    final clampedLookback = lookbackDays.clamp(0, 7);
    final nameById = <int, String>{
      for (final p in products) p.id: p.name,
    };

    final tagDayCount = <String, int>{};
    final tagProductCounts = <String, Map<int, int>>{};

    for (final entry in logs.entries) {
      final tags = entry.value.skinCheckIn;
      if (tags.isEmpty) continue;
      final date = _parseDateKey(entry.key);
      if (date == null) continue;

      final usedInWindow = <int>{};
      for (var offset = 0; offset <= clampedLookback; offset++) {
        final d = DateTime(date.year, date.month, date.day - offset);
        final rec = logs[StreakCalculator.dateKey(d)];
        if (rec == null) continue;
        usedInWindow.addAll(rec.amCheckedIds);
        usedInWindow.addAll(rec.pmCheckedIds);
      }
      usedInWindow.retainWhere(nameById.containsKey);

      for (final tag in tags) {
        if (!kSkinCheckInTags.contains(tag)) continue;
        tagDayCount[tag] = (tagDayCount[tag] ?? 0) + 1;
        final counts = tagProductCounts.putIfAbsent(tag, () => <int, int>{});
        for (final id in usedInWindow) {
          counts[id] = (counts[id] ?? 0) + 1;
        }
      }
    }

    final summaries = <TagCorrelationSummary>[];
    for (final tag in kSkinCheckInTags) {
      final days = tagDayCount[tag] ?? 0;
      if (days == 0) continue;
      final counts = tagProductCounts[tag] ?? const <int, int>{};
      final observations = <ProductTagObservation>[
        for (final e in counts.entries)
          ProductTagObservation(
            productId: e.key,
            productName: nameById[e.key]!,
            precedingCount: e.value,
            totalTagDays: days,
          ),
      ]..sort((a, b) {
          final byCount = b.precedingCount.compareTo(a.precedingCount);
          if (byCount != 0) return byCount;
          return a.productName
              .toLowerCase()
              .compareTo(b.productName.toLowerCase());
        });

      summaries.add(
        TagCorrelationSummary(
          tag: tag,
          taggedDays: days,
          topProducts: List<ProductTagObservation>.unmodifiable(
            observations.take(maxProductsPerTag),
          ),
        ),
      );
    }

    return List<TagCorrelationSummary>.unmodifiable(summaries);
  }

  static DateTime? _parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }
}
