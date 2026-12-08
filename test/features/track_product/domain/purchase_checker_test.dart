import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/domain/purchase_checker.dart';

void main() {
  group('PurchaseChecker and WishlistItem (AMPM-057)', () {
    test('detects ingredient actives, shelf overlaps, avoid list, and fit', () {
      final shelf = [
        SkinCareProduct(
          id: 1,
          name: 'My Niacinamide Serum',
          type: ProductType.serum,
          useTime: UseTime.both,
          actives: const {ActiveIngredient.niacinamide},
        ),
        SkinCareProduct(
          id: 2,
          name: 'Finished Serum',
          type: ProductType.serum,
          useTime: UseTime.both,
          status: ProductStatus.finished,
          actives: const {ActiveIngredient.niacinamide},
        ),
      ];

      final result = PurchaseChecker.check(
        name: 'Candidate Fragrance Serum',
        type: ProductType.serum,
        useTime: UseTime.pm,
        shelf: shelf,
        ingredientsText: 'Aqua, Niacinamide, Retinol, Fragrance',
        avoidList: const ['Fragrance'],
        today: DateTime(2026, 12, 8),
      );

      expect(result.effectiveActives, {
        ActiveIngredient.niacinamide,
        ActiveIngredient.retinol,
      });
      expect(result.fitSummary, contains('Night (PM) only'));
      expect(result.sameTypeOverlaps.map((p) => p.id), [1]);
      expect(result.sameActiveOverlaps.map((p) => p.id), [1]);
      expect(result.avoidMatches, ['Fragrance']);
      expect(result.hasAnyOverlap, isTrue);
    });

    test('WishlistItem JSON round-trip and invalid payload rejection', () {
      final item = WishlistItem(
        id: 'w1',
        name: 'BHA Toner',
        type: ProductType.toner,
        useTime: UseTime.pm,
        actives: const {ActiveIngredient.bha},
        ingredientsText: 'Aqua, Salicylic Acid',
      );
      final decoded = WishlistItem.tryFromJson(item.toJson());
      expect(decoded, isNotNull);
      expect(decoded!.name, 'BHA Toner');
      expect(decoded.actives, {ActiveIngredient.bha});

      expect(WishlistItem.tryFromJson({'id': '', 'name': 'X'}), isNull);
    });
  });
}
