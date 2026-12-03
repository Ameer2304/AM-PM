import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Summary of active ingredients on the shelf (excluding expired items) and
/// weekly exposure counted directly from the current [RoutinePlan].
class ActivesOverview {
  final int totalProducts;
  final int activeProductsCount;
  final int expiredCount;
  final Map<ActiveIngredient, int> countsByActive;
  final List<ActiveIngredient> duplicateActives;
  final List<String> duplicateNotices;
  final int retinolNights;
  final int ahaNights;
  final int maskNights;
  final int sunscreenMornings;

  const ActivesOverview({
    required this.totalProducts,
    required this.activeProductsCount,
    required this.expiredCount,
    required this.countsByActive,
    required this.duplicateActives,
    required this.duplicateNotices,
    required this.retinolNights,
    required this.ahaNights,
    required this.maskNights,
    required this.sunscreenMornings,
  });

  String get weeklyExposureSummary =>
      'Weekly plan: $retinolNights retinol ${retinolNights == 1 ? 'night' : 'nights'}, '
      '$ahaNights AHA ${ahaNights == 1 ? 'night' : 'nights'}, '
      '$maskNights mask ${maskNights == 1 ? 'night' : 'nights'}, '
      '$sunscreenMornings sunscreen ${sunscreenMornings == 1 ? 'morning' : 'mornings'}';
}

String _activePhrase(ActiveIngredient active) =>
    active == ActiveIngredient.aha ? 'AHA' : active.label.toLowerCase();

/// Computes shelf active counts (excluding products expired before [now]),
/// neutral duplicate notices (`>= 2` products per active), and weekly exposure
/// counts read directly from [plan].
ActivesOverview activesOverview(
  List<SkinCareProduct> products,
  RoutinePlan plan,
  DateTime now,
) {
  final todayDate = DateTime(now.year, now.month, now.day);
  final counts = <ActiveIngredient, int>{
    for (final active in ActiveIngredient.values) active: 0,
  };

  var expiredCount = 0;
  var activeProductsCount = 0;

  for (final product in products) {
    final expiry = product.expiryDate;
    if (expiry != null) {
      final expiryDay = DateTime(expiry.year, expiry.month, expiry.day);
      if (expiryDay.isBefore(todayDate)) {
        expiredCount++;
        continue;
      }
    }
    activeProductsCount++;
    for (final active in product.actives) {
      counts[active] = (counts[active] ?? 0) + 1;
    }
  }

  final duplicateActives = <ActiveIngredient>[];
  final duplicateNotices = <String>[];
  for (final active in ActiveIngredient.values) {
    final count = counts[active] ?? 0;
    if (count >= 2) {
      duplicateActives.add(active);
      duplicateNotices.add('$count products contain ${_activePhrase(active)}');
    }
  }

  var retinolNights = 0;
  var ahaNights = 0;
  var maskNights = 0;
  var sunscreenMornings = 0;

  for (final day in plan.days.values) {
    if (day.pmLabel == 'Retinol night') retinolNights++;
    if (day.pmLabel == 'AHA night') ahaNights++;
    if (day.pmLabel == 'Mask night') maskNights++;
    if (day.am.any((step) => step.type == ProductType.sunscreen)) {
      sunscreenMornings++;
    }
  }

  return ActivesOverview(
    totalProducts: products.length,
    activeProductsCount: activeProductsCount,
    expiredCount: expiredCount,
    countsByActive: Map<ActiveIngredient, int>.unmodifiable(counts),
    duplicateActives: List<ActiveIngredient>.unmodifiable(duplicateActives),
    duplicateNotices: List<String>.unmodifiable(duplicateNotices),
    retinolNights: retinolNights,
    ahaNights: ahaNights,
    maskNights: maskNights,
    sunscreenMornings: sunscreenMornings,
  );
}
