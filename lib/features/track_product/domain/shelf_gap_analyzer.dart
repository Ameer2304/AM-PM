import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Machine-readable categories for routine gaps detected on the shelf.
enum ShelfGapCode {
  missingSunscreenWithStrongActives,
  missingSunscreen,
  missingCleanser,
  missingMoisturizer,
}

/// A single actionable routine-gap suggestion derived from the user's shelf.
/// Never recommends brands or products to buy.
class ShelfGap {
  final ShelfGapCode code;
  final String title;
  final String detail;

  const ShelfGap({
    required this.code,
    required this.title,
    required this.detail,
  });
}

/// Pure-Dart analyzer that identifies missing routine essentials on the shelf
/// (`AMPM-010`). Only points out routine gaps; never recommends brands.
class ShelfGapAnalyzer {
  static bool _isExpired(SkinCareProduct product, DateTime todayDate) {
    final expiry = product.expiryDate;
    if (expiry == null) return false;
    final expiryDay = DateTime(expiry.year, expiry.month, expiry.day);
    return expiryDay.isBefore(todayDate);
  }

  /// Returns routine gaps for a non-empty [products] shelf as of [today].
  /// Products that are expired or marked [ProductStatus.paused] /
  /// [ProductStatus.finished] do not count as covering an essential step.
  static List<ShelfGap> analyze(
    List<SkinCareProduct> products,
    DateTime today,
  ) {
    if (products.isEmpty) return const [];

    final todayDate = DateTime(today.year, today.month, today.day);
    final usable = [
      for (final p in products)
        if (p.status == ProductStatus.active && !_isExpired(p, todayDate)) p,
    ];

    final hasSunscreen = usable.any((p) => p.type == ProductType.sunscreen);
    final hasCleanser = usable.any((p) => p.type == ProductType.cleanser);
    final hasMoisturizer = usable.any((p) => p.type == ProductType.moisturizer);
    final hasStrongActive = usable.any(
      (p) =>
          p.type != ProductType.sunscreen &&
          (p.actives.contains(ActiveIngredient.retinol) ||
              p.actives.contains(ActiveIngredient.aha)),
    );

    final gaps = <ShelfGap>[];

    if (!hasSunscreen) {
      if (hasStrongActive) {
        gaps.add(
          const ShelfGap(
            code: ShelfGapCode.missingSunscreenWithStrongActives,
            title: 'Add a daily sunscreen',
            detail:
                'You have retinol or AHA on your shelf, which can increase sun sensitivity. Daily morning sunscreen helps protect your skin.',
          ),
        );
      } else {
        gaps.add(
          const ShelfGap(
            code: ShelfGapCode.missingSunscreen,
            title: 'No sunscreen on your shelf',
            detail:
                'Daily morning sunscreen helps protect your skin and keep dark marks from worsening.',
          ),
        );
      }
    }

    if (!hasCleanser) {
      gaps.add(
        const ShelfGap(
          code: ShelfGapCode.missingCleanser,
          title: 'No cleanser on your shelf',
          detail:
              'A gentle cleanser helps remove sunscreen and buildup before your routine steps.',
        ),
      );
    }

    if (!hasMoisturizer) {
      gaps.add(
        const ShelfGap(
          code: ShelfGapCode.missingMoisturizer,
          title: 'No moisturizer on your shelf',
          detail:
              'A moisturizer helps support your skin barrier, especially alongside active ingredients.',
        ),
      );
    }

    return List<ShelfGap>.unmodifiable(gaps);
  }
}
