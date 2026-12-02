import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Pure Dart planner that turns a product shelf into a 7-day AM/PM skincare
/// routine while avoiding strong-active clashes and enforcing layering order.
class RoutineEngine {
  static const List<ProductType> _amLayerOrder = [
    ProductType.cleanser,
    ProductType.toner,
    ProductType.serum,
    ProductType.treatment,
    ProductType.moisturizer,
    ProductType.sunscreen,
  ];

  static const List<ProductType> _pmLayerOrder = [
    ProductType.cleanser,
    ProductType.mask,
    ProductType.toner,
    ProductType.serum,
    ProductType.treatment,
    ProductType.moisturizer,
  ];

  /// Generates a deterministic Monday–Sunday [RoutinePlan] for [products].
  ///
  /// Excludes products expired before [today] (defaults to [DateTime.now]),
  /// schedules strong actives (retinol, AHA) and masks using [config], and
  /// collects non-fatal [RoutineWarning]s.
  static RoutinePlan generate(
    List<SkinCareProduct> products, {
    DateTime? today,
    RoutineConfig config = const RoutineConfig(),
  }) {
    final reference = today ?? DateTime.now();
    final todayDate = DateTime(reference.year, reference.month, reference.day);

    final sortedProducts = List<SkinCareProduct>.from(products)
      ..sort((a, b) => a.id.compareTo(b.id));

    final warnings = <RoutineWarning>[];
    final validProducts = <SkinCareProduct>[];

    // Rule 1: Exclude expired products.
    for (final product in sortedProducts) {
      final expiry = product.expiryDate;
      if (expiry != null) {
        final expiryDay = DateTime(expiry.year, expiry.month, expiry.day);
        if (expiryDay.isBefore(todayDate)) {
          warnings.add(
            RoutineWarning(
              code: RoutineWarningCode.expiredProduct,
              message:
                  '${product.name} is expired and was excluded from your routine.',
            ),
          );
          continue;
        }
      }
      validProducts.add(product);
    }

    // Partition products into daily AM/PM pools, mask pool, and strong-active pools.
    final amProducts = <SkinCareProduct>[];
    final pmBaseProducts = <SkinCareProduct>[];
    final maskProducts = <SkinCareProduct>[];
    final retinolProducts = <SkinCareProduct>[];
    final ahaProducts = <SkinCareProduct>[];

    for (final product in validProducts) {
      final hasRetinol = product.actives.contains(ActiveIngredient.retinol);
      final hasAha = product.actives.contains(ActiveIngredient.aha);
      final isStrongActive = hasRetinol || hasAha;

      // Rule 3: Sunscreen is always AM only, never appears in PM.
      if (product.type == ProductType.sunscreen) {
        amProducts.add(product);
        continue;
      }

      // Rules 4, 7: Strong actives (retinol / AHA) are PM only.
      if (isStrongActive) {
        if (hasRetinol && hasAha) {
          warnings.add(
            RoutineWarning(
              code: RoutineWarningCode.retinolAndAhaInSameProduct,
              message:
                  '${product.name} contains both Retinol and AHA; treating it as a Retinol product.',
            ),
          );
        }

        if (product.useTime == UseTime.am || product.useTime == UseTime.both) {
          warnings.add(
            RoutineWarning(
              code: RoutineWarningCode.strongActiveMovedToNight,
              message:
                  '${product.name} contains a strong active and was moved to PM only.',
            ),
          );
        }

        if (hasRetinol) {
          retinolProducts.add(product);
        } else {
          ahaProducts.add(product);
        }
        continue;
      }

      // Rule 3: Mask is always PM only (scheduled on rest nights per Rule 9).
      if (product.type == ProductType.mask) {
        maskProducts.add(product);
        continue;
      }

      // Rules 3 & 8: Non-strong products follow their useTime every day.
      if (product.useTime == UseTime.am || product.useTime == UseTime.both) {
        amProducts.add(product);
      }
      if (product.useTime == UseTime.pm || product.useTime == UseTime.both) {
        pmBaseProducts.add(product);
      }
    }

    // Rule 2: Multiple sunscreens or multiple cleansers in the same slot.
    final amSunscreenCount =
        amProducts.where((p) => p.type == ProductType.sunscreen).length;
    if (amSunscreenCount > 1) {
      warnings.add(
        const RoutineWarning(
          code: RoutineWarningCode.multipleSunscreens,
          message: 'Multiple sunscreens are scheduled in the AM routine.',
        ),
      );
    }

    final amCleanserCount =
        amProducts.where((p) => p.type == ProductType.cleanser).length;
    final pmCleanserCount =
        pmBaseProducts.where((p) => p.type == ProductType.cleanser).length;
    if (amCleanserCount > 1 && pmCleanserCount > 1) {
      warnings.add(
        const RoutineWarning(
          code: RoutineWarningCode.multipleCleansers,
          message:
              'Multiple cleansers are scheduled in the AM and PM routines.',
        ),
      );
    } else if (amCleanserCount > 1) {
      warnings.add(
        const RoutineWarning(
          code: RoutineWarningCode.multipleCleansers,
          message: 'Multiple cleansers are scheduled in the AM routine.',
        ),
      );
    } else if (pmCleanserCount > 1) {
      warnings.add(
        const RoutineWarning(
          code: RoutineWarningCode.multipleCleansers,
          message: 'Multiple cleansers are scheduled in the PM routine.',
        ),
      );
    }

    // Rule 10: Shelf completeness warnings.
    if (amSunscreenCount == 0) {
      warnings.add(
        const RoutineWarning(
          code: RoutineWarningCode.missingSunscreen,
          message: 'Add a sunscreen: it matters for dark marks',
        ),
      );
    }

    final hasCleanserOnShelf =
        validProducts.any((p) => p.type == ProductType.cleanser);
    if (!hasCleanserOnShelf) {
      warnings.add(
        const RoutineWarning(
          code: RoutineWarningCode.missingCleanser,
          message: 'No cleanser on your shelf.',
        ),
      );
    }

    final hasMoisturizerOnShelf =
        validProducts.any((p) => p.type == ProductType.moisturizer);
    if (!hasMoisturizerOnShelf) {
      warnings.add(
        const RoutineWarning(
          code: RoutineWarningCode.missingMoisturizer,
          message: 'No moisturizer on your shelf.',
        ),
      );
    }

    // Rule 5: Spread strong-active nights evenly across weekdays 1 (Mon) .. 7 (Sun).
    final retinolNights = retinolProducts.isNotEmpty
        ? config.retinolNightsPerWeek.clamp(
            RoutineConfig.minNights,
            RoutineConfig.maxRetinolNights,
          )
        : 0;
    final ahaNights = ahaProducts.isNotEmpty
        ? config.ahaNightsPerWeek.clamp(
            RoutineConfig.minNights,
            RoutineConfig.maxAhaNights,
          )
        : 0;
    final totalStrongNights = retinolNights + ahaNights;

    final strongNightActives = <int, ActiveIngredient>{};
    if (totalStrongNights > 0) {
      var remainingRetinol = retinolNights;
      var remainingAha = ahaNights;
      var preferRetinol = true;

      for (var k = 0; k < totalStrongNights; k++) {
        final weekday = ((k * 7) ~/ totalStrongNights) + 1;
        final ActiveIngredient chosen;
        if (preferRetinol) {
          if (remainingRetinol > 0) {
            chosen = ActiveIngredient.retinol;
            remainingRetinol--;
          } else {
            chosen = ActiveIngredient.aha;
            remainingAha--;
          }
        } else {
          if (remainingAha > 0) {
            chosen = ActiveIngredient.aha;
            remainingAha--;
          } else {
            chosen = ActiveIngredient.retinol;
            remainingRetinol--;
          }
        }
        preferRetinol = !preferRetinol;
        strongNightActives[weekday] = chosen;
      }
    }

    // Rule 9: Assign mask nights to the first maskNightsPerWeek rest nights.
    final restWeekdays = <int>[
      for (var day = 1; day <= 7; day++)
        if (!strongNightActives.containsKey(day)) day,
    ];
    final maskNightsCount = maskProducts.isNotEmpty
        ? config.maskNightsPerWeek.clamp(0, restWeekdays.length)
        : 0;
    final maskWeekdays = restWeekdays.take(maskNightsCount).toSet();

    // Build the immutable AM steps (same every day).
    final amSteps = List<RoutineStep>.unmodifiable(_buildAmSteps(amProducts));

    // Rule 6: Rotate strong-active products in id order across their nights.
    var retinolIndex = 0;
    var ahaIndex = 0;

    final days = <int, DayRoutine>{};
    for (var weekday = 1; weekday <= 7; weekday++) {
      final strongActive = strongNightActives[weekday];
      SkinCareProduct? strongProduct;
      String pmLabel;

      if (strongActive == ActiveIngredient.retinol) {
        strongProduct =
            retinolProducts[retinolIndex % retinolProducts.length];
        retinolIndex++;
        pmLabel = 'Retinol night';
      } else if (strongActive == ActiveIngredient.aha) {
        strongProduct = ahaProducts[ahaIndex % ahaProducts.length];
        ahaIndex++;
        pmLabel = 'AHA night';
      } else if (maskWeekdays.contains(weekday)) {
        pmLabel = 'Mask night';
      } else {
        pmLabel = 'Rest night';
      }

      final pmSteps = List<RoutineStep>.unmodifiable(
        _buildPmSteps(
          pmBaseProducts: pmBaseProducts,
          masks: maskWeekdays.contains(weekday) ? maskProducts : const [],
          strongActiveProduct: strongProduct,
        ),
      );

      days[weekday] = DayRoutine(
        am: amSteps,
        pm: pmSteps,
        pmLabel: pmLabel,
      );
    }

    return RoutinePlan(
      days: Map<int, DayRoutine>.unmodifiable(days),
      warnings: List<RoutineWarning>.unmodifiable(warnings),
    );
  }

  static List<RoutineStep> _buildAmSteps(List<SkinCareProduct> amProducts) {
    final steps = <RoutineStep>[];
    for (final slotType in _amLayerOrder) {
      final matching = amProducts.where((p) => p.type == slotType).toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      for (final product in matching) {
        steps.add(RoutineStep(product: product, type: product.type));
      }
    }
    return steps;
  }

  /// Builds ordered PM steps using the engine's layering order (`_pmLayerOrder`)
  /// and deterministic `id` tie-breaking. Reused by single-day overrides so
  /// swaps obey the exact same layering rules as weekly plan generation.
  static List<RoutineStep> buildPmSteps({
    required List<SkinCareProduct> pmBaseProducts,
    required List<SkinCareProduct> masks,
    required SkinCareProduct? strongActiveProduct,
  }) {
    return List<RoutineStep>.unmodifiable(
      _buildPmSteps(
        pmBaseProducts: pmBaseProducts,
        masks: masks,
        strongActiveProduct: strongActiveProduct,
      ),
    );
  }

  static List<RoutineStep> _buildPmSteps({
    required List<SkinCareProduct> pmBaseProducts,
    required List<SkinCareProduct> masks,
    required SkinCareProduct? strongActiveProduct,
  }) {
    final steps = <RoutineStep>[];
    for (final slotType in _pmLayerOrder) {
      if (slotType == ProductType.mask) {
        final sortedMasks = List<SkinCareProduct>.from(masks)
          ..sort((a, b) => a.id.compareTo(b.id));
        for (final mask in sortedMasks) {
          steps.add(RoutineStep(product: mask, type: mask.type));
        }
        continue;
      }

      final matching = pmBaseProducts.where((p) => p.type == slotType).toList();
      // Rule 9: Strong-active product goes in the treatment position.
      if (slotType == ProductType.treatment && strongActiveProduct != null) {
        matching.add(strongActiveProduct);
      }
      matching.sort((a, b) => a.id.compareTo(b.id));

      for (final product in matching) {
        steps.add(RoutineStep(product: product, type: product.type));
      }
    }
    return steps;
  }
}
