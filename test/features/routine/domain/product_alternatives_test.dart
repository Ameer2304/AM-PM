import 'package:am_pm/features/routine/domain/product_alternatives.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Monday 2026-12-07 -> Retinol night under default config.
  final monday = DateTime(2026, 12, 7);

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

  group('ProductAlternativesFinder', () {
    test('suggests owned active same-type alternative for paused product', () {
      final pausedMoist = prod(
        id: 1,
        name: 'Primary Cream',
        type: ProductType.moisturizer,
        status: ProductStatus.paused,
      );
      final backupMoist = prod(
        id: 2,
        name: 'Backup Gel Cream',
        type: ProductType.moisturizer,
      );
      final shelf = [pausedMoist, backupMoist];
      final plan = RoutinePlanner.generate(shelf, today: monday);

      final results = ProductAlternativesFinder.findForDay(
        shelf: shelf,
        effectiveDay: plan.forDate(monday),
        today: monday,
      );

      expect(results, hasLength(1));
      expect(results.first.product.id, 1);
      expect(results.first.reason, UnavailableReason.paused);
      expect(results.first.alternatives.map((p) => p.id), [2]);
      expect(results.first.formattedAlternatives, 'Backup Gel Cream');
    });

    test('suggests owned alternative for expired product excluded by engine', () {
      final expiredSpf = prod(
        id: 1,
        name: 'Old SPF',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
        expiryDate: DateTime(2026, 12, 1),
      );
      final freshSpf = prod(
        id: 2,
        name: 'Fresh Mineral SPF',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
      );
      final shelf = [expiredSpf, freshSpf];
      final plan = RoutinePlanner.generate(shelf, today: monday);

      final results = ProductAlternativesFinder.findForDay(
        shelf: shelf,
        effectiveDay: plan.forDate(monday),
        today: monday,
      );

      expect(results, hasLength(1));
      expect(results.first.product.id, 1);
      expect(results.first.reason, UnavailableReason.expired);
      expect(results.first.appliesToAm, isTrue);
      expect(results.first.appliesToPm, isFalse);
      expect(results.first.alternatives.map((p) => p.id), [2]);
    });

    test('never suggests AHA to replace retinol or during retinol night', () {
      final finishedRetinol = prod(
        id: 1,
        name: 'Finished Retinol',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
        status: ProductStatus.finished,
      );
      final ahaTreatment = prod(
        id: 2,
        name: 'AHA Liquid',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.aha},
      );
      final gentleTreatment = prod(
        id: 3,
        name: 'Centella Soothing Gel',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.centella},
      );
      final shelf = [finishedRetinol, ahaTreatment, gentleTreatment];
      final plan = RoutinePlanner.generate(shelf, today: monday);

      final results = ProductAlternativesFinder.findForDay(
        shelf: shelf,
        effectiveDay: plan.forDate(monday),
        today: monday,
      );

      expect(results, hasLength(1));
      expect(results.first.alternatives.map((p) => p.id), [3]);
    });

    test('never suggests strong active during irritation mode or for gentle step', () {
      final pausedGentleSerum = prod(
        id: 1,
        name: 'Paused Niacinamide',
        type: ProductType.serum,
        useTime: UseTime.both,
        actives: {ActiveIngredient.niacinamide},
        status: ProductStatus.paused,
      );
      final retinolSerum = prod(
        id: 2,
        name: 'Retinol Serum',
        type: ProductType.serum,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
      );
      final shelf = [pausedGentleSerum, retinolSerum];
      final plan = RoutinePlanner.generate(shelf, today: monday);

      final results = ProductAlternativesFinder.findForDay(
        shelf: shelf,
        effectiveDay: plan.forDate(monday),
        today: monday,
        isIrritationActive: true,
      );

      expect(results, hasLength(1));
      expect(results.first.alternatives, isEmpty);
    });

    test('ranks exact active match first and caps suggestions to 2', () {
      final pausedSerum = prod(
        id: 1,
        name: 'Paused Niacinamide',
        type: ProductType.serum,
        useTime: UseTime.both,
        actives: {ActiveIngredient.niacinamide},
        status: ProductStatus.paused,
      );
      final plainSerum = prod(
        id: 2,
        name: 'Plain Serum',
        type: ProductType.serum,
        useTime: UseTime.both,
      );
      final matchingSerum = prod(
        id: 3,
        name: 'Backup Niacinamide',
        type: ProductType.serum,
        useTime: UseTime.both,
        actives: {ActiveIngredient.niacinamide},
      );
      final thirdSerum = prod(
        id: 4,
        name: 'Centella Serum',
        type: ProductType.serum,
        useTime: UseTime.both,
        actives: {ActiveIngredient.centella},
      );
      final shelf = [pausedSerum, plainSerum, matchingSerum, thirdSerum];
      final plan = RoutinePlanner.generate(shelf, today: monday);

      final results = ProductAlternativesFinder.findForDay(
        shelf: shelf,
        effectiveDay: plan.forDate(monday),
        today: monday,
      );

      expect(results, hasLength(1));
      expect(results.first.alternatives.map((p) => p.id), [3, 2]);
      expect(
        results.first.formattedAlternatives,
        'Backup Niacinamide or Plain Serum',
      );
    });

    test('returns empty list when all scheduled products are active and fresh', () {
      final shelf = [
        prod(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        prod(id: 2, name: 'Moisturizer', type: ProductType.moisturizer),
      ];
      final plan = RoutinePlanner.generate(
        shelf,
        today: monday,
        config: RoutineConfig.defaults,
      );

      expect(
        ProductAlternativesFinder.findForDay(
          shelf: shelf,
          effectiveDay: plan.forDate(monday),
          today: monday,
        ),
        isEmpty,
      );
    });
  });
}
