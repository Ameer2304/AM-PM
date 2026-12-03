import 'package:am_pm/features/routine/domain/routine_engine.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/actives_overview.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 4, 10, 30);

  test('returns zero counts and empty notices for empty shelf', () {
    final plan = RoutineEngine.generate(const [], today: now);
    final result = activesOverview(const [], plan, now);

    expect(result.totalProducts, 0);
    expect(result.activeProductsCount, 0);
    expect(result.expiredCount, 0);
    for (final active in ActiveIngredient.values) {
      expect(result.countsByActive[active], 0);
    }
    expect(result.duplicateNotices, isEmpty);
    expect(result.retinolNights, 0);
    expect(result.ahaNights, 0);
    expect(result.maskNights, 0);
    expect(result.sunscreenMornings, 0);
  });

  test('excludes expired products from active counts and duplicates while keeping same-day expiry',
      () {
    final products = [
      SkinCareProduct(
        id: 1,
        name: 'Old Retinol',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
        expiryDate: DateTime(2026, 12, 3), // Expired yesterday
      ),
      SkinCareProduct(
        id: 2,
        name: 'Current Retinol',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
        expiryDate: DateTime(2026, 12, 4), // Expires today -> still valid
      ),
      SkinCareProduct(
        id: 3,
        name: 'Daily SPF',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
      ),
    ];
    final plan = RoutineEngine.generate(products, today: now);
    final result = activesOverview(products, plan, now);

    expect(result.totalProducts, 3);
    expect(result.activeProductsCount, 2);
    expect(result.expiredCount, 1);
    expect(result.countsByActive[ActiveIngredient.retinol], 1);
    expect(result.duplicateNotices, isEmpty);
    expect(result.retinolNights, 2);
    expect(result.sunscreenMornings, 7);
  });

  test('reports neutral duplicate notices when two or more products share an active',
      () {
    final products = [
      SkinCareProduct(
        id: 1,
        name: 'Retinol A',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
      ),
      SkinCareProduct(
        id: 2,
        name: 'Retinol B',
        type: ProductType.serum,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
      ),
      SkinCareProduct(
        id: 3,
        name: 'AHA Toner',
        type: ProductType.toner,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.aha},
      ),
      SkinCareProduct(
        id: 4,
        name: 'AHA Peel',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.aha},
      ),
    ];
    final plan = RoutineEngine.generate(products, today: now);
    final result = activesOverview(products, plan, now);

    expect(result.countsByActive[ActiveIngredient.retinol], 2);
    expect(result.countsByActive[ActiveIngredient.aha], 2);
    expect(
      result.duplicateNotices,
      [
        '2 products contain retinol',
        '2 products contain AHA',
      ],
    );
  });

  test('counts multi-active products across every selected active', () {
    final products = [
      SkinCareProduct(
        id: 1,
        name: 'Multi Serum',
        type: ProductType.serum,
        useTime: UseTime.both,
        actives: {
          ActiveIngredient.niacinamide,
          ActiveIngredient.alphaArbutin,
          ActiveIngredient.centella,
        },
      ),
    ];
    final plan = RoutineEngine.generate(products, today: now);
    final result = activesOverview(products, plan, now);

    expect(result.countsByActive[ActiveIngredient.niacinamide], 1);
    expect(result.countsByActive[ActiveIngredient.alphaArbutin], 1);
    expect(result.countsByActive[ActiveIngredient.centella], 1);
    expect(result.countsByActive[ActiveIngredient.retinol], 0);
    expect(result.countsByActive[ActiveIngredient.aha], 0);
    expect(result.duplicateNotices, isEmpty);
  });

  test('reads weekly exposure directly from real plan including zero strong nights',
      () {
    final products = [
      SkinCareProduct(
        id: 1,
        name: 'Retinol Serum',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
      ),
      SkinCareProduct(
        id: 2,
        name: 'Clay Mask',
        type: ProductType.mask,
        useTime: UseTime.pm,
      ),
      SkinCareProduct(
        id: 3,
        name: 'SPF 50',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
      ),
    ];
    const config = RoutineConfig(
      retinolNightsPerWeek: 0,
      ahaNightsPerWeek: 0,
      maskNightsPerWeek: 2,
    );
    final plan = RoutineEngine.generate(products, today: now, config: config);
    final result = activesOverview(products, plan, now);

    expect(result.retinolNights, 0);
    expect(result.ahaNights, 0);
    expect(result.maskNights, 2);
    expect(result.sunscreenMornings, 7);
    expect(
      result.weeklyExposureSummary,
      'Weekly plan: 0 retinol nights, 0 AHA nights, 2 mask nights, 7 sunscreen mornings',
    );
  });
}
