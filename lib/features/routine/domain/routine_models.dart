import 'dart:convert';

import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Experience level presets derived from [RoutineConfig]'s three weekly counts.
enum ExperienceLevel {
  beginner('Beginner'),
  intermediate('Intermediate'),
  advanced('Advanced'),
  custom('Custom');

  final String label;

  const ExperienceLevel(this.label);
}

/// App-convention starting frequency presets shared by UI, tests, and docs.
/// Every preset satisfies [RoutineConfig.isValid].
const Map<ExperienceLevel, RoutineConfig> kExperienceLevelPresets = {
  ExperienceLevel.beginner: RoutineConfig(
    retinolNightsPerWeek: 1,
    ahaNightsPerWeek: 1,
    maskNightsPerWeek: 1,
  ),
  ExperienceLevel.intermediate: RoutineConfig(
    retinolNightsPerWeek: 2,
    ahaNightsPerWeek: 1,
    maskNightsPerWeek: 1,
  ),
  ExperienceLevel.advanced: RoutineConfig(
    retinolNightsPerWeek: 3,
    ahaNightsPerWeek: 2,
    maskNightsPerWeek: 1,
  ),
};

/// Derives the [ExperienceLevel] matching [config]'s three weekly counts
/// (ignoring [RoutineConfig.bufferRetinol]), or [ExperienceLevel.custom].
ExperienceLevel experienceLevelFor(RoutineConfig config) {
  for (final entry in kExperienceLevelPresets.entries) {
    final preset = entry.value;
    if (config.retinolNightsPerWeek == preset.retinolNightsPerWeek &&
        config.ahaNightsPerWeek == preset.ahaNightsPerWeek &&
        config.maskNightsPerWeek == preset.maskNightsPerWeek) {
      return entry.key;
    }
  }
  return ExperienceLevel.custom;
}

/// Weekly frequency settings used by [RoutineEngine.generate].
class RoutineConfig {
  static const int minNights = 0;
  static const int daysPerWeek = 7;
  static const int maxRetinolNights = 3;
  static const int maxAhaNights = 3;
  static const int maxMaskNights = daysPerWeek;
  static const RoutineConfig defaults = RoutineConfig();

  final int retinolNightsPerWeek;
  final int ahaNightsPerWeek;
  final int maskNightsPerWeek;
  final bool bufferRetinol;

  const RoutineConfig({
    this.retinolNightsPerWeek = 2,
    this.ahaNightsPerWeek = 1,
    this.maskNightsPerWeek = 1,
    this.bufferRetinol = false,
  });

  /// Maximum mask nights that can be scheduled alongside [retinolNights] and
  /// [ahaNights] (masks run only on rest nights).
  static int maxMaskNightsFor(int retinolNights, int ahaNights) =>
      (daysPerWeek - retinolNights - ahaNights).clamp(minNights, maxMaskNights);

  int get maxMaskNightsAllowed =>
      maxMaskNightsFor(retinolNightsPerWeek, ahaNightsPerWeek);

  bool get isValid =>
      retinolNightsPerWeek >= minNights &&
      retinolNightsPerWeek <= maxRetinolNights &&
      ahaNightsPerWeek >= minNights &&
      ahaNightsPerWeek <= maxAhaNights &&
      maskNightsPerWeek >= minNights &&
      maskNightsPerWeek <= maxMaskNightsAllowed;

  bool get isAtMaxStrongFrequency =>
      retinolNightsPerWeek >= maxRetinolNights ||
      ahaNightsPerWeek >= maxAhaNights;

  bool get isDefault => this == defaults;

  RoutineConfig copyWith({
    int? retinolNightsPerWeek,
    int? ahaNightsPerWeek,
    int? maskNightsPerWeek,
    bool? bufferRetinol,
  }) {
    return RoutineConfig(
      retinolNightsPerWeek: retinolNightsPerWeek ?? this.retinolNightsPerWeek,
      ahaNightsPerWeek: ahaNightsPerWeek ?? this.ahaNightsPerWeek,
      maskNightsPerWeek: maskNightsPerWeek ?? this.maskNightsPerWeek,
      bufferRetinol: bufferRetinol ?? this.bufferRetinol,
    );
  }

  /// Applies a preset's weekly counts while keeping [bufferRetinol] unchanged.
  RoutineConfig? withExperienceLevel(ExperienceLevel level) {
    final preset = kExperienceLevelPresets[level];
    if (preset == null) return null;
    return copyWith(
      retinolNightsPerWeek: preset.retinolNightsPerWeek,
      ahaNightsPerWeek: preset.ahaNightsPerWeek,
      maskNightsPerWeek: preset.maskNightsPerWeek,
    );
  }

  /// Returns an updated config (clamping mask nights to the remaining rest
  /// nights), or `null` if [value] is outside `0..maxRetinolNights`.
  RoutineConfig? withRetinolNights(int value) {
    if (value < minNights || value > maxRetinolNights) return null;
    final maxMask = maxMaskNightsFor(value, ahaNightsPerWeek);
    return copyWith(
      retinolNightsPerWeek: value,
      maskNightsPerWeek: maskNightsPerWeek.clamp(minNights, maxMask),
    );
  }

  /// Returns an updated config (clamping mask nights to the remaining rest
  /// nights), or `null` if [value] is outside `0..maxAhaNights`.
  RoutineConfig? withAhaNights(int value) {
    if (value < minNights || value > maxAhaNights) return null;
    final maxMask = maxMaskNightsFor(retinolNightsPerWeek, value);
    return copyWith(
      ahaNightsPerWeek: value,
      maskNightsPerWeek: maskNightsPerWeek.clamp(minNights, maxMask),
    );
  }

  /// Returns an updated config or `null` if [value] is outside
  /// `0..maxMaskNightsAllowed`.
  RoutineConfig? withMaskNights(int value) {
    if (value < minNights || value > maxMaskNightsAllowed) return null;
    return copyWith(maskNightsPerWeek: value);
  }

  RoutineConfig withBufferRetinol(bool value) =>
      copyWith(bufferRetinol: value);

  Map<String, dynamic> toJson() => {
        'retinolNights': retinolNightsPerWeek,
        'ahaNights': ahaNightsPerWeek,
        'maskNights': maskNightsPerWeek,
        'bufferRetinol': bufferRetinol,
      };

  /// Strictly parses and validates a JSON object, returning `null` if any
  /// field is missing, wrongly typed, or outside the engine limits.
  /// `bufferRetinol` is optional (missing means `false`); if present it must
  /// be a boolean.
  static RoutineConfig? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final retinol = raw['retinolNights'];
    final aha = raw['ahaNights'];
    final mask = raw['maskNights'];
    if (retinol is! int || aha is! int || mask is! int) return null;
    final hasBuffer = raw.containsKey('bufferRetinol');
    final rawBuffer = raw['bufferRetinol'];
    if (hasBuffer && rawBuffer is! bool) return null;
    final config = RoutineConfig(
      retinolNightsPerWeek: retinol,
      ahaNightsPerWeek: aha,
      maskNightsPerWeek: mask,
      bufferRetinol: (rawBuffer as bool?) ?? false,
    );
    return config.isValid ? config : null;
  }

  /// Decodes a persisted Hive JSON string, returning `null` when [raw] is
  /// corrupt or invalid. Clamps stored 1.3.0 values that exceed the current
  /// limits (within `0..7`) instead of treating them as corrupt.
  static RoutineConfig? tryFromStorageJsonString(dynamic raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final retinol = decoded['retinolNights'];
      final aha = decoded['ahaNights'];
      final mask = decoded['maskNights'];
      if (retinol is! int || aha is! int || mask is! int) return null;
      final hasBuffer = decoded.containsKey('bufferRetinol');
      final rawBuffer = decoded['bufferRetinol'];
      if (hasBuffer && rawBuffer is! bool) return null;
      if (retinol < minNights ||
          retinol > daysPerWeek ||
          aha < minNights ||
          aha > daysPerWeek ||
          mask < minNights ||
          mask > daysPerWeek) {
        return null;
      }
      final clampedRetinol = retinol.clamp(minNights, maxRetinolNights);
      final clampedAha = aha.clamp(minNights, maxAhaNights);
      final maxMask = maxMaskNightsFor(clampedRetinol, clampedAha);
      return RoutineConfig(
        retinolNightsPerWeek: clampedRetinol,
        ahaNightsPerWeek: clampedAha,
        maskNightsPerWeek: mask.clamp(minNights, maxMask),
        bufferRetinol: (rawBuffer as bool?) ?? false,
      );
    } catch (_) {
      return null;
    }
  }

  /// Decodes a persisted Hive JSON string, falling back to [defaults] on
  /// missing or corrupt data.
  static RoutineConfig fromStorageJsonString(String? raw) =>
      tryFromStorageJsonString(raw) ?? defaults;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RoutineConfig &&
        other.retinolNightsPerWeek == retinolNightsPerWeek &&
        other.ahaNightsPerWeek == ahaNightsPerWeek &&
        other.maskNightsPerWeek == maskNightsPerWeek &&
        other.bufferRetinol == bufferRetinol;
  }

  @override
  int get hashCode => Object.hash(
        retinolNightsPerWeek,
        ahaNightsPerWeek,
        maskNightsPerWeek,
        bufferRetinol,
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
  final String? note;

  const RoutineStep({
    required this.product,
    required this.type,
    this.note,
  });

  /// Human-readable step detail (e.g. `'Moisturizer'` or `'Moisturizer (buffer)'`).
  String get detailLabel =>
      (note == null || note!.isEmpty) ? type.label : '${type.label} ($note)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RoutineStep &&
        other.product.id == product.id &&
        other.product.name == product.name &&
        other.product.note == product.note &&
        other.type == type &&
        other.note == note;
  }

  @override
  int get hashCode =>
      Object.hash(product.id, product.name, product.note, type, note);

  @override
  String toString() => note == null
      ? 'RoutineStep(${product.name}, ${type.name})'
      : 'RoutineStep(${product.name}, ${type.name}, $note)';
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
