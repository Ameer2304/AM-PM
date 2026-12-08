import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/domain/shelf_gap_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 7);

  SkinCareProduct prod({
    required int id,
    required String name,
    required ProductType type,
    UseTime useTime = UseTime.both,
    Set<ActiveIngredient> actives = const {},
    ProductStatus status = ProductStatus.active,
    DateTime? expiryDate,
  }) =>
      SkinCareProduct(
        id: id,
        name: name,
        type: type,
        useTime: useTime,
        actives: actives,
        status: status,
        expiryDate: expiryDate,
      );

  group('ShelfGapAnalyzer', () {
    test('returns no gaps for an empty shelf', () {
      expect(ShelfGapAnalyzer.analyze(const [], today), isEmpty);
    });

    test('returns no gaps when active cleanser, moisturizer, and sunscreen exist', () {
      final shelf = [
        prod(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        prod(id: 2, name: 'Moisturizer', type: ProductType.moisturizer),
        prod(
          id: 3,
          name: 'Sunscreen',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];

      expect(ShelfGapAnalyzer.analyze(shelf, today), isEmpty);
    });

    test('highlights SPF gap specifically when retinol or AHA is on shelf', () {
      final shelf = [
        prod(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        prod(id: 2, name: 'Moisturizer', type: ProductType.moisturizer),
        prod(
          id: 3,
          name: 'Retinol Serum',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
      ];

      final gaps = ShelfGapAnalyzer.analyze(shelf, today);
      expect(gaps.map((g) => g.code), [
        ShelfGapCode.missingSunscreenWithStrongActives,
      ]);
      expect(gaps.first.title, 'Add a daily sunscreen');
      expect(gaps.first.detail.toLowerCase(), contains('retinol or aha'));
    });

    test('reports generic missing sunscreen when no strong actives are present', () {
      final shelf = [
        prod(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        prod(id: 2, name: 'Moisturizer', type: ProductType.moisturizer),
      ];

      final gaps = ShelfGapAnalyzer.analyze(shelf, today);
      expect(gaps.map((g) => g.code), [ShelfGapCode.missingSunscreen]);
    });

    test('paused, finished, and expired essentials still count as gaps', () {
      final shelf = [
        prod(
          id: 1,
          name: 'Paused Cleanser',
          type: ProductType.cleanser,
          status: ProductStatus.paused,
        ),
        prod(
          id: 2,
          name: 'Finished Moisturizer',
          type: ProductType.moisturizer,
          status: ProductStatus.finished,
        ),
        prod(
          id: 3,
          name: 'Expired SPF',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
          expiryDate: DateTime(2026, 12, 6),
        ),
      ];

      final gaps = ShelfGapAnalyzer.analyze(shelf, today);
      expect(gaps.map((g) => g.code), [
        ShelfGapCode.missingSunscreen,
        ShelfGapCode.missingCleanser,
        ShelfGapCode.missingMoisturizer,
      ]);
    });

    test('product expiring today still counts as usable', () {
      final shelf = [
        prod(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        prod(id: 2, name: 'Moisturizer', type: ProductType.moisturizer),
        prod(
          id: 3,
          name: 'Sunscreen',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
          expiryDate: today,
        ),
      ];

      expect(ShelfGapAnalyzer.analyze(shelf, today), isEmpty);
    });
  });
}
