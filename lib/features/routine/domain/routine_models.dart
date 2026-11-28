import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Weekly frequency settings used by [RoutineEngine.generate].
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

/// Machine-readable categories for warnings emitted by [RoutineEngine].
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

/// A non-fatal warning produced while building a [RoutinePlan].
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

/// A single product application step within an AM or PM routine.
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

/// Scheduled morning steps, night steps, and night label for one weekday.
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

/// Full Monday (1) through Sunday (7) routine plan and any generated warnings.
class RoutinePlan {
  final Map<int, DayRoutine> days;
  final List<RoutineWarning> warnings;

  const RoutinePlan({
    required this.days,
    required this.warnings,
  });

  /// Returns the [DayRoutine] scheduled for [date]'s weekday (1 = Mon .. 7 = Sun).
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
