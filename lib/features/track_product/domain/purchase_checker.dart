import 'package:am_pm/features/routine/domain/active_rules.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/track_product/domain/avoid_list.dart';
import 'package:am_pm/features/track_product/domain/ingredient_dictionary.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Persisted offline wishlist entry (`AMPM-057`).
class WishlistItem {
  static const int maxItems = 50;

  final String id;
  final String name;
  final ProductType type;
  final UseTime useTime;
  final Set<ActiveIngredient> actives;
  final String? ingredientsText;

  WishlistItem({
    required this.id,
    required this.name,
    required this.type,
    required this.useTime,
    Iterable<ActiveIngredient>? actives,
    this.ingredientsText,
  }) : actives = Set<ActiveIngredient>.unmodifiable(actives ?? const {});

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'useTime': useTime.name,
        'actives': actives.map((a) => a.name).toList()..sort(),
        if (ingredientsText != null && ingredientsText!.trim().isNotEmpty)
          'ingredientsText': ingredientsText!.trim(),
      };

  static WishlistItem? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final name = raw['name'];
    final rawType = raw['type'];
    final rawUse = raw['useTime'];
    if (id is! String || id.isEmpty || name is! String || name.trim().isEmpty) {
      return null;
    }
    final type = ProductType.values.where((t) => t.name == rawType).firstOrNull;
    final useTime = UseTime.values.where((u) => u.name == rawUse).firstOrNull;
    if (type == null || useTime == null) return null;

    final rawActives = raw['actives'];
    final parsedActives = <ActiveIngredient>{};
    if (rawActives is List) {
      for (final item in rawActives) {
        if (item is String) {
          final match = ActiveIngredient.values
              .where((a) => a.name == item)
              .firstOrNull;
          if (match != null) parsedActives.add(match);
        }
      }
    }
    final rawIng = raw['ingredientsText'];
    return WishlistItem(
      id: id,
      name: name.trim(),
      type: type,
      useTime: useTime,
      actives: parsedActives,
      ingredientsText: rawIng is String && rawIng.trim().isNotEmpty
          ? rawIng.trim()
          : null,
    );
  }
}

/// Pure-Dart result for "What if I buy this?" (`AMPM-057`).
class PurchaseCheckResult {
  final IngredientParseResult? parseResult;
  final Set<ActiveIngredient> effectiveActives;
  final String fitSummary;
  final List<SkinCareProduct> sameTypeOverlaps;
  final List<SkinCareProduct> sameActiveOverlaps;
  final List<String> avoidMatches;
  final List<ActiveRuleNotice> interactionNotices;

  const PurchaseCheckResult({
    required this.parseResult,
    required this.effectiveActives,
    required this.fitSummary,
    required this.sameTypeOverlaps,
    required this.sameActiveOverlaps,
    required this.avoidMatches,
    required this.interactionNotices,
  });

  bool get hasAnyOverlap =>
      sameTypeOverlaps.isNotEmpty || sameActiveOverlaps.isNotEmpty;
}

/// Offline purchase fit & shelf overlap checker (`AMPM-057`).
/// Never recommends brands — only compares against the user's own shelf and rules.
class PurchaseChecker {
  static PurchaseCheckResult check({
    required String name,
    required ProductType type,
    required UseTime useTime,
    required List<SkinCareProduct> shelf,
    Set<ActiveIngredient> manualActives = const {},
    String ingredientsText = '',
    List<String> avoidList = const [],
    RoutineConfig config = RoutineConfig.defaults,
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);

    final trimmedIngredients = ingredientsText.trim();
    final parseResult = trimmedIngredients.isEmpty
        ? null
        : IngredientDictionary.parseIngredientList(trimmedIngredients);
    final effectiveActives = Set<ActiveIngredient>.unmodifiable({
      ...manualActives,
      if (parseResult != null) ...parseResult.detectedActives,
    });

    final activeShelf = [
      for (final p in shelf)
        if (p.status == ProductStatus.active &&
            (p.effectiveExpiryDate == null ||
                !DateTime(
                  p.effectiveExpiryDate!.year,
                  p.effectiveExpiryDate!.month,
                  p.effectiveExpiryDate!.day,
                ).isBefore(todayDate)))
          p,
    ];

    final sameType = [
      for (final p in activeShelf)
        if (p.type == type) p,
    ];

    final sameActive = [
      for (final p in activeShelf)
        if (effectiveActives.isNotEmpty &&
            p.actives.any(effectiveActives.contains))
          p,
    ];

    final isStrong = type != ProductType.sunscreen &&
        (effectiveActives.contains(ActiveIngredient.retinol) ||
            effectiveActives.contains(ActiveIngredient.aha));
    final String fitSummary;
    if (type == ProductType.sunscreen) {
      fitSummary = 'Fits in Morning (AM) as your final step.';
    } else if (isStrong) {
      fitSummary =
          'Fits in Night (PM) only — Retinol and AHA are scheduled on separate nights.';
    } else if (type == ProductType.mask) {
      fitSummary = 'Fits on Mask nights in PM.';
    } else {
      fitSummary = 'Fits in ${useTime.label} as a ${type.label}.';
    }

    final avoidMatches = AvoidListRules.findMatches(
      name: name,
      note: trimmedIngredients.isEmpty ? null : trimmedIngredients,
      avoidList: avoidList,
    );

    final candidate = SkinCareProduct(
      id: 2147482999,
      name: name.trim().isEmpty ? 'Candidate product' : name.trim(),
      type: type,
      useTime: useTime,
      actives: effectiveActives,
    );
    final hypotheticalPlan = RoutinePlanner.generate(
      [...activeShelf, candidate],
      today: todayDate,
      config: config,
    );
    final interactionNotices =
        ActiveRuleEvaluator.evaluatePlan(hypotheticalPlan);

    return PurchaseCheckResult(
      parseResult: parseResult,
      effectiveActives: effectiveActives,
      fitSummary: fitSummary,
      sameTypeOverlaps: List<SkinCareProduct>.unmodifiable(sameType),
      sameActiveOverlaps: List<SkinCareProduct>.unmodifiable(sameActive),
      avoidMatches: List<String>.unmodifiable(avoidMatches),
      interactionNotices: interactionNotices,
    );
  }
}
