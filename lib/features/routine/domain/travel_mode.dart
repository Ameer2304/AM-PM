import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Carry-on liquid check result for one packed product (`AMPM-067`).
class TravelPackingItem {
  final SkinCareProduct product;
  final bool exceedsCarryOnItemLimit;

  const TravelPackingItem({
    required this.product,
    required this.exceedsCarryOnItemLimit,
  });
}

/// Summary of the optional carry-on packing check (`AMPM-067`).
class TravelPackingSummary {
  final List<TravelPackingItem> items;
  final int knownTotalMl;
  final int unknownVolumeCount;
  final bool exceedsCarryOnBagLimit;

  const TravelPackingSummary({
    required this.items,
    required this.knownTotalMl,
    required this.unknownVolumeCount,
    required this.exceedsCarryOnBagLimit,
  });

  int get oversizedCount =>
      items.where((i) => i.exceedsCarryOnItemLimit).length;
}

/// Persisted travel mode range (`AMPM-067`): lighter essential routine
/// (cleanser, moisturizer, sunscreen) plus optional carry-on volume check.
class TravelMode {
  static const int maxCarryOnItemMl = 100;
  static const int maxCarryOnBagMl = 1000;
  static const Set<ProductType> essentialTypes = {
    ProductType.cleanser,
    ProductType.moisturizer,
    ProductType.sunscreen,
  };

  final DateTime startDate;
  final DateTime endDate;
  final bool checkCarryOnVolume;

  TravelMode({
    required DateTime startDate,
    required DateTime endDate,
    this.checkCarryOnVolume = true,
  })  : startDate = DateTime(startDate.year, startDate.month, startDate.day),
        endDate = DateTime(endDate.year, endDate.month, endDate.day);

  bool isActiveOn(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return !d.isBefore(startDate) && !d.isAfter(endDate);
  }

  bool isExpiredOn(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return d.isAfter(endDate);
  }

  /// Filters [routine] down to lightweight travel essentials (cleanser,
  /// moisturizer, sunscreen) without altering the underlying weekly plan.
  static DayRoutine buildLighterRoutine(DayRoutine routine) {
    final am = routine.am
        .where((s) => essentialTypes.contains(s.type))
        .toList(growable: false);
    final pm = routine.pm
        .where((s) => essentialTypes.contains(s.type))
        .toList(growable: false);
    return DayRoutine(
      am: List<RoutineStep>.unmodifiable(am),
      pm: List<RoutineStep>.unmodifiable(pm),
      pmLabel: 'Travel night',
    );
  }

  /// Builds a packing checklist of active, non-expired essential products and
  /// checks optional `volumeMl` against 100 ml per-item / 1000 ml bag limits.
  static TravelPackingSummary buildPackingChecklist(
    List<SkinCareProduct> products, {
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);

    final packed = <TravelPackingItem>[];
    var totalMl = 0;
    var unknownCount = 0;

    for (final p in products) {
      if (p.status != ProductStatus.active) continue;
      if (!essentialTypes.contains(p.type)) continue;
      final exp = p.effectiveExpiryDate;
      if (exp != null &&
          DateTime(exp.year, exp.month, exp.day).isBefore(todayDate)) {
        continue;
      }
      final vol = p.volumeMl;
      if (vol == null) {
        unknownCount++;
      } else {
        totalMl += vol;
      }
      packed.add(
        TravelPackingItem(
          product: p,
          exceedsCarryOnItemLimit: vol != null && vol > maxCarryOnItemMl,
        ),
      );
    }

    return TravelPackingSummary(
      items: List<TravelPackingItem>.unmodifiable(packed),
      knownTotalMl: totalMl,
      unknownVolumeCount: unknownCount,
      exceedsCarryOnBagLimit: totalMl > maxCarryOnBagMl,
    );
  }

  Map<String, dynamic> toJson() => {
        'startDate': StreakCalculator.dateKey(startDate),
        'endDate': StreakCalculator.dateKey(endDate),
        'checkCarryOnVolume': checkCarryOnVolume,
      };

  static TravelMode? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final rawStart = raw['startDate'];
    final rawEnd = raw['endDate'];
    if (rawStart is! String || rawEnd is! String) return null;
    final start = StreakCalculator.parseDateKey(rawStart);
    final end = StreakCalculator.parseDateKey(rawEnd);
    if (start == null || end == null || end.isBefore(start)) return null;
    final check = raw['checkCarryOnVolume'];
    return TravelMode(
      startDate: start,
      endDate: end,
      checkCarryOnVolume: check is bool ? check : true,
    );
  }
}
