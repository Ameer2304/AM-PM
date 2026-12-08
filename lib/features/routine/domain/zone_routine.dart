import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Per-zone AM/PM summary for body and targeted zones (`AMPM-082`).
class ZoneRoutineSummary {
  final BodyZone zone;
  final List<SkinCareProduct> amProducts;
  final List<SkinCareProduct> pmProducts;
  final Set<ActiveIngredient> activeIngredients;

  const ZoneRoutineSummary({
    required this.zone,
    required this.amProducts,
    required this.pmProducts,
    required this.activeIngredients,
  });
}

/// Cross-zone strong-active tracking notice (`AMPM-082`).
class CrossZoneActiveNotice {
  final ActiveIngredient active;
  final List<BodyZone> zones;
  final String message;

  const CrossZoneActiveNotice({
    required this.active,
    required this.zones,
    required this.message,
  });
}

/// Pure-Dart analyzer for body & targeted zone routines (Neck & chest, Back,
/// Lips) and cross-zone strong-active tracking (`AMPM-082`).
class ZoneRoutineAnalyzer {
  static const Set<ActiveIngredient> _trackedCrossZoneActives = {
    ActiveIngredient.retinol,
    ActiveIngredient.aha,
    ActiveIngredient.bha,
    ActiveIngredient.benzoylPeroxide,
  };

  static bool _isEligible(SkinCareProduct p, DateTime todayDate) {
    if (p.status != ProductStatus.active) return false;
    final exp = p.effectiveExpiryDate;
    if (exp != null) {
      final expDay = DateTime(exp.year, exp.month, exp.day);
      if (expDay.isBefore(todayDate)) return false;
    }
    return true;
  }

  /// Builds routine summaries for non-Face body/targeted zones that have at
  /// least one eligible active product on the shelf.
  static List<ZoneRoutineSummary> buildZoneSummaries(
    List<SkinCareProduct> products, {
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final eligible = products.where((p) => _isEligible(p, todayDate)).toList();

    final summaries = <ZoneRoutineSummary>[];
    for (final zone in BodyZone.values) {
      if (zone == BodyZone.face) continue;
      final zoneProducts = eligible.where((p) => p.zone == zone).toList()
        ..sort((a, b) => a.type.index.compareTo(b.type.index));
      if (zoneProducts.isEmpty) continue;

      final am = zoneProducts
          .where((p) => p.useTime == UseTime.am || p.useTime == UseTime.both)
          .toList();
      final pm = zoneProducts
          .where((p) => p.useTime == UseTime.pm || p.useTime == UseTime.both)
          .toList();
      final actives = <ActiveIngredient>{
        for (final p in zoneProducts) ...p.actives,
      };
      summaries.add(
        ZoneRoutineSummary(
          zone: zone,
          amProducts: List<SkinCareProduct>.unmodifiable(am),
          pmProducts: List<SkinCareProduct>.unmodifiable(pm),
          activeIngredients: Set<ActiveIngredient>.unmodifiable(actives),
        ),
      );
    }
    return List<ZoneRoutineSummary>.unmodifiable(summaries);
  }

  /// Flags strong actives (`Retinol`, `AHA`, `BHA`, `Benzoyl peroxide`) used
  /// across multiple zones (e.g. Face + Neck & chest) so the user can watch
  /// for cumulative irritation.
  static List<CrossZoneActiveNotice> evaluateCrossZoneActives(
    List<SkinCareProduct> products, {
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final zonesByActive = <ActiveIngredient, Set<BodyZone>>{};

    for (final p in products) {
      if (!_isEligible(p, todayDate)) continue;
      for (final active in p.actives) {
        if (!_trackedCrossZoneActives.contains(active)) continue;
        zonesByActive.putIfAbsent(active, () => <BodyZone>{}).add(p.zone);
      }
    }

    final notices = <CrossZoneActiveNotice>[];
    for (final entry in zonesByActive.entries) {
      if (entry.value.length < 2) continue;
      final orderedZones = [
        for (final z in BodyZone.values)
          if (entry.value.contains(z)) z,
      ];
      final zoneNames = orderedZones.map((z) => z.label).join(', ');
      final extra = orderedZones.contains(BodyZone.neckChest)
          ? ' Neck & chest skin is thinner and can irritate faster.'
          : '';
      notices.add(
        CrossZoneActiveNotice(
          active: entry.key,
          zones: List<BodyZone>.unmodifiable(orderedZones),
          message:
              '${entry.key.label} is used across multiple zones ($zoneNames).$extra',
        ),
      );
    }
    return List<CrossZoneActiveNotice>.unmodifiable(notices);
  }
}
