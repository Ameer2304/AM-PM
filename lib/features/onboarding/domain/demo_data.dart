import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

const String onboardingCompletedStorageKey = 'am_pm_onboarding_completed';
const String demoModeActiveStorageKey = 'am_pm_demo_mode_active';

/// Sample 6-product shelf matching `docs/ROUTINE_RULES.md` for optional
/// demo-data mode (`AMPM-071`).
List<SkinCareProduct> buildDemoShelf() => [
      SkinCareProduct(
        id: 1001,
        name: 'Gentle Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.both,
      ),
      SkinCareProduct(
        id: 1002,
        name: 'AHA Toner',
        type: ProductType.toner,
        useTime: UseTime.pm,
        actives: const {ActiveIngredient.aha},
      ),
      SkinCareProduct(
        id: 1003,
        name: 'Retinol Night Treatment',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: const {ActiveIngredient.retinol},
      ),
      SkinCareProduct(
        id: 1004,
        name: 'Niacinamide Serum',
        type: ProductType.serum,
        useTime: UseTime.both,
        actives: const {ActiveIngredient.niacinamide},
      ),
      SkinCareProduct(
        id: 1005,
        name: 'Centella Moisturizer',
        type: ProductType.moisturizer,
        useTime: UseTime.both,
        actives: const {ActiveIngredient.centella},
      ),
      SkinCareProduct(
        id: 1006,
        name: 'Daily Sunscreen',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
      ),
    ];
