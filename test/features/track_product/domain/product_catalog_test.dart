import 'package:am_pm/features/track_product/domain/product_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProductCatalog (AMPM-043)', () {
    test('contains populated offline entries with formatted display names and subtitles', () {
      expect(ProductCatalog.entries, isNotEmpty);
      for (final entry in ProductCatalog.entries) {
        expect(entry.brand.trim(), isNotEmpty);
        expect(entry.name.trim(), isNotEmpty);
        expect(entry.displayName, contains(entry.brand));
        expect(entry.displayName, contains(entry.name));
        expect(entry.subtitle, contains(entry.type.label));
      }
    });

    test('search ignores short/blank queries, matches multi-token across brand/name/variant, and caps limit', () {
      expect(ProductCatalog.search(''), isEmpty);
      expect(ProductCatalog.search('a'), isEmpty);
      expect(ProductCatalog.search('   c   '), isEmpty);

      final retinol = ProductCatalog.search('cerave retinol');
      expect(retinol, isNotEmpty);
      expect(
        retinol.any((e) => e.displayName == 'CeraVe Resurfacing Retinol Serum'),
        isTrue,
      );

      final variantMatch = ProductCatalog.search('4% bpo');
      expect(variantMatch.length, 1);
      expect(variantMatch.first.brand, 'PanOxyl');

      final capped = ProductCatalog.search('the', limit: 2);
      expect(capped.length, lessThanOrEqualTo(2));
    });
  });
}
