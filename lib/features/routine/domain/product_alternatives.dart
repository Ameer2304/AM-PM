import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Why a scheduled or shelf product is currently unavailable.
enum UnavailableReason {
  expired('Expired'),
  paused('Paused'),
  finished('Finished');

  final String label;
  const UnavailableReason(this.label);
}

/// Owned, compatible alternative suggestion(s) for a paused, finished, or
/// expired product (`AMPM-077`). Uses only products already on the user's shelf.
class ProductAlternativeSuggestion {
  final SkinCareProduct product;
  final UnavailableReason reason;
  final bool appliesToAm;
  final bool appliesToPm;
  final List<SkinCareProduct> alternatives;

  const ProductAlternativeSuggestion({
    required this.product,
    required this.reason,
    required this.appliesToAm,
    required this.appliesToPm,
    required this.alternatives,
  });

  bool get hasAlternatives => alternatives.isNotEmpty;

  String get formattedAlternatives {
    if (alternatives.isEmpty) return '';
    if (alternatives.length == 1) return alternatives.first.name;
    return '${alternatives[0].name} or ${alternatives[1].name}';
  }
}

/// Pure-Dart finder that suggests owned, routine-rule-compatible alternatives
/// when a scheduled product is paused, finished, or expired (`AMPM-077`).
class ProductAlternativesFinder {
  static const int maxSuggestionsPerProduct = 2;

  static bool isExpired(SkinCareProduct product, DateTime today) {
    final expiry = product.expiryDate;
    if (expiry == null) return false;
    final todayDate = DateTime(today.year, today.month, today.day);
    final expiryDate = DateTime(expiry.year, expiry.month, expiry.day);
    return expiryDate.isBefore(todayDate);
  }

  static bool _isStrongActive(SkinCareProduct p) =>
      p.type != ProductType.sunscreen &&
      (p.actives.contains(ActiveIngredient.retinol) ||
          p.actives.contains(ActiveIngredient.aha));

  static bool _hasRetinol(SkinCareProduct p) =>
      p.type != ProductType.sunscreen &&
      p.actives.contains(ActiveIngredient.retinol);

  static bool _hasAha(SkinCareProduct p) =>
      p.type != ProductType.sunscreen &&
      p.actives.contains(ActiveIngredient.aha);

  static bool _setsEqual(Set<ActiveIngredient> a, Set<ActiveIngredient> b) =>
      a.length == b.length && a.containsAll(b);

  /// Finds alternative suggestions for any paused/finished products scheduled
  /// in [effectiveDay] and any expired products on [shelf] as of [today].
  static List<ProductAlternativeSuggestion> findForDay({
    required List<SkinCareProduct> shelf,
    required DayRoutine effectiveDay,
    required DateTime today,
    bool isIrritationActive = false,
  }) {
    if (shelf.isEmpty) return const [];

    final amIds = effectiveDay.am.map((s) => s.product.id).toSet();
    final pmIds = effectiveDay.pm.map((s) => s.product.id).toSet();

    // Active usable candidates on the shelf.
    final usableCandidates = [
      for (final p in shelf)
        if (p.status == ProductStatus.active && !isExpired(p, today)) p,
    ];

    // Collect unavailable products deterministically by product.id ascending.
    final sortedShelf = List<SkinCareProduct>.from(shelf)
      ..sort((a, b) => a.id.compareTo(b.id));

    final suggestions = <ProductAlternativeSuggestion>[];

    for (final target in sortedShelf) {
      final expired = isExpired(target, today);
      final inAm = amIds.contains(target.id);
      final inPm = pmIds.contains(target.id);

      UnavailableReason? reason;
      late final bool appliesToAm;
      late final bool appliesToPm;

      if (expired) {
        reason = UnavailableReason.expired;
        appliesToAm = target.type == ProductType.sunscreen ||
            (!_isStrongActive(target) &&
                target.type != ProductType.mask &&
                target.useTime != UseTime.pm);
        appliesToPm = target.type != ProductType.sunscreen &&
            (_isStrongActive(target) ||
                target.type == ProductType.mask ||
                target.useTime != UseTime.am);
      } else if ((inAm || inPm) && target.status == ProductStatus.paused) {
        reason = UnavailableReason.paused;
        appliesToAm = inAm;
        appliesToPm = inPm;
      } else if ((inAm || inPm) && target.status == ProductStatus.finished) {
        reason = UnavailableReason.finished;
        appliesToAm = inAm;
        appliesToPm = inPm;
      } else {
        continue;
      }

      // Check other active PM steps for strong-active clash avoidance.
      final pmHasOtherRetinol = effectiveDay.pm.any(
        (s) => s.product.id != target.id && _hasRetinol(s.product),
      );
      final pmHasOtherAha = effectiveDay.pm.any(
        (s) => s.product.id != target.id && _hasAha(s.product),
      );

      final compatible = <SkinCareProduct>[];
      for (final candidate in usableCandidates) {
        if (candidate.id == target.id) continue;
        if (candidate.type != target.type) continue;

        final candStrong = _isStrongActive(candidate);
        final candRetinol = _hasRetinol(candidate);
        final candAha = _hasAha(candidate);

        // During Irritation Mode, never suggest a strong active.
        if (isIrritationActive && candStrong) continue;

        // Never replace a gentle product with a strong active.
        if (!_isStrongActive(target) && candStrong) continue;

        // Enforce Routine Rules: never combine Retinol and AHA on the same night.
        if ((_hasRetinol(target) || pmHasOtherRetinol) && candAha) continue;
        if ((_hasAha(target) || pmHasOtherAha) && candRetinol) continue;

        // Time-of-day compatibility.
        if (target.type != ProductType.sunscreen) {
          if (appliesToAm && !appliesToPm) {
            if (candStrong || candidate.useTime == UseTime.pm) continue;
          } else if (appliesToPm && !appliesToAm) {
            final usablePm = candStrong ||
                candidate.type == ProductType.mask ||
                candidate.useTime != UseTime.am;
            if (!usablePm) continue;
          } else if (appliesToAm && appliesToPm) {
            // Target is used in both AM and PM; candidate cannot be strong active.
            if (candStrong) continue;
          }
        }

        compatible.add(candidate);
      }

      compatible.sort((a, b) => _compareCandidates(target, a, b));

      suggestions.add(
        ProductAlternativeSuggestion(
          product: target,
          reason: reason,
          appliesToAm: appliesToAm,
          appliesToPm: appliesToPm,
          alternatives: List<SkinCareProduct>.unmodifiable(
            compatible.take(maxSuggestionsPerProduct),
          ),
        ),
      );
    }

    return List<ProductAlternativeSuggestion>.unmodifiable(suggestions);
  }

  static int _scoreCandidate(SkinCareProduct target, SkinCareProduct cand) {
    var score = 0;
    if (_setsEqual(target.actives, cand.actives)) score += 8;
    if (_hasRetinol(target) && _hasRetinol(cand)) score += 4;
    if (_hasAha(target) && _hasAha(cand)) score += 4;
    if (cand.useTime == target.useTime) {
      score += 2;
    } else if (cand.useTime == UseTime.both) {
      score += 1;
    }
    return score;
  }

  static int _compareCandidates(
    SkinCareProduct target,
    SkinCareProduct a,
    SkinCareProduct b,
  ) {
    final byScore =
        _scoreCandidate(target, b).compareTo(_scoreCandidate(target, a));
    if (byScore != 0) return byScore;
    return a.id.compareTo(b.id);
  }
}
