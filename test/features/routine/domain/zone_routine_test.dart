import 'package:am_pm/features/routine/domain/zone_routine.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 9);

  group('ZoneRoutineAnalyzer', () {
    test('buildZoneSummaries groups non-Face active non-expired products by zone and slot', () {
      final products = [
        SkinCareProduct(
          id: 1,
          name: 'Face Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
          zone: BodyZone.face,
        ),
        SkinCareProduct(
          id: 2,
          name: 'Neck Cream',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
          zone: BodyZone.neckChest,
        ),
        SkinCareProduct(
          id: 3,
          name: 'Neck Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.am,
          zone: BodyZone.neckChest,
        ),
        SkinCareProduct(
          id: 4,
          name: 'Back BHA Spray',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.bha},
          zone: BodyZone.back,
          expiryDate: today, // expires today -> still eligible
        ),
        SkinCareProduct(
          id: 5,
          name: 'Expired Lip Balm',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
          zone: BodyZone.lips,
          expiryDate: DateTime(2026, 12, 8),
        ),
        SkinCareProduct(
          id: 6,
          name: 'Paused Lip Mask',
          type: ProductType.mask,
          useTime: UseTime.pm,
          zone: BodyZone.lips,
          status: ProductStatus.paused,
        ),
      ];

      final summaries = ZoneRoutineAnalyzer.buildZoneSummaries(
        products,
        today: today,
      );

      expect(summaries.map((s) => s.zone).toList(), [
        BodyZone.neckChest,
        BodyZone.back,
      ]);

      final neck = summaries[0];
      expect(neck.amProducts.map((p) => p.name).toList(), [
        'Neck Cleanser',
        'Neck Cream',
      ]);
      expect(neck.pmProducts.map((p) => p.name).toList(), ['Neck Cream']);
      expect(neck.activeIngredients, isEmpty);

      final back = summaries[1];
      expect(back.amProducts, isEmpty);
      expect(back.pmProducts.map((p) => p.name).toList(), ['Back BHA Spray']);
      expect(back.activeIngredients, {ActiveIngredient.bha});
    });

    test('evaluateCrossZoneActives flags strong actives used across multiple zones', () {
      final products = [
        SkinCareProduct(
          id: 1,
          name: 'Face Retinol',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol, ActiveIngredient.niacinamide},
          zone: BodyZone.face,
        ),
        SkinCareProduct(
          id: 2,
          name: 'Neck Retinol',
          type: ProductType.serum,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol, ActiveIngredient.niacinamide},
          zone: BodyZone.neckChest,
        ),
        SkinCareProduct(
          id: 3,
          name: 'Back BHA',
          type: ProductType.toner,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.bha},
          zone: BodyZone.back,
        ),
        SkinCareProduct(
          id: 4,
          name: 'Expired Face BHA',
          type: ProductType.toner,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.bha},
          zone: BodyZone.face,
          expiryDate: DateTime(2026, 12, 8),
        ),
      ];

      final notices = ZoneRoutineAnalyzer.evaluateCrossZoneActives(
        products,
        today: today,
      );

      expect(notices.length, 1);
      expect(notices.first.active, ActiveIngredient.retinol);
      expect(notices.first.zones, [BodyZone.face, BodyZone.neckChest]);
      expect(
        notices.first.message,
        contains('Neck & chest skin is thinner and can irritate faster.'),
      );
    });
  });
}
