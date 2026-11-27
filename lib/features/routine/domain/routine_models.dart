import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

class RoutineConfig {
  final int retinolNightsPerWeek;
  final int ahaNightsPerWeek;
  final int maskNightsPerWeek;

  const RoutineConfig({
    this.retinolNightsPerWeek = 2,
    this.ahaNightsPerWeek = 1,
    this.maskNightsPerWeek = 1,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RoutineConfig &&
        other.retinolNightsPerWeek == retinolNightsPerWeek &&
        other.ahaNightsPerWeek == ahaNightsPerWeek &&
        other.maskNightsPerWeek == maskNightsPerWeek;
  }

  @override
  int get hashCode => Object.hash(
        retinolNightsPerWeek,
        ahaNightsPerWeek,
        maskNightsPerWeek,
      );
}

enum RoutineWarningCode {
  expiredProduct,
  multipleSunscreens,
  multipleCleansers,
  strongActiveMovedToNight,
  retinolAndAhaInSameProduct,
  missingSunscreen,
  missingCleanser,
  missingMoisturizer,
}

class RoutineWarning {
  final RoutineWarningCode code;
  final String message;

  const RoutineWarning({
    required this.code,
    required this.message,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RoutineWarning &&
        other.code == code &&
        other.message == message;
  }

  @override
  int get hashCode => Object.hash(code, message);

  @override
  String toString() => 'RoutineWarning($code: $message)';
}

class RoutineStep {
  final SkinCareProduct product;
  final ProductType type;

  const RoutineStep({
    required this.product,
    required this.type,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RoutineStep &&
        other.product.id == product.id &&
        other.product.name == product.name &&
        other.type == type;
  }

  @override
  int get hashCode => Object.hash(product.id, product.name, type);

  @override
  String toString() => 'RoutineStep(${product.name}, ${type.name})';
}

class DayRoutine {
  final List<RoutineStep> am;
  final List<RoutineStep> pm;
  final String pmLabel;

  const DayRoutine({
    required this.am,
    required this.pm,
    required this.pmLabel,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DayRoutine) return false;
    return other.pmLabel == pmLabel &&
        _listEquals(other.am, am) &&
        _listEquals(other.pm, pm);
  }

  @override
  int get hashCode => Object.hash(
        pmLabel,
        Object.hashAll(am),
        Object.hashAll(pm),
      );
}

class RoutinePlan {
  final Map<int, DayRoutine> days;
  final List<RoutineWarning> warnings;

  const RoutinePlan({
    required this.days,
    required this.warnings,
  });

  DayRoutine forDate(DateTime date) => days[date.weekday]!;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! RoutinePlan) return false;
    if (other.days.length != days.length) return false;
    for (final entry in days.entries) {
      if (other.days[entry.key] != entry.value) return false;
    }
    return _listEquals(other.warnings, warnings);
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAllUnordered(
          days.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAll(warnings),
      );
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
