import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';

/// Persisted state for confirm-only retinol ramp-up (`AMPM-007`).
/// Starts at 1 night/week and only raises frequency when the user confirms.
class RetinolRampUp {
  static const int minStepNights = 1;
  static const int maxStepNights = RoutineConfig.maxRetinolNights;
  static const int suggestedDaysPerStep = 14;

  final DateTime startDate;
  final int currentNights;

  RetinolRampUp({
    required DateTime startDate,
    required this.currentNights,
  })  : assert(currentNights >= minStepNights && currentNights <= maxStepNights),
        startDate = DateTime(startDate.year, startDate.month, startDate.day);

  int? get nextNights =>
      currentNights < maxStepNights ? currentNights + 1 : null;

  int daysAtCurrentStep(DateTime today) {
    final a = DateTime.utc(startDate.year, startDate.month, startDate.day);
    final b = DateTime.utc(today.year, today.month, today.day);
    final diff = b.difference(a).inDays;
    return diff < 0 ? 0 : diff;
  }

  bool isReadyToStepUp(DateTime today) =>
      nextNights != null && daysAtCurrentStep(today) >= suggestedDaysPerStep;

  Map<String, dynamic> toJson() => {
        'startDate': StreakCalculator.dateKey(startDate),
        'currentNights': currentNights,
      };

  static RetinolRampUp? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final rawDate = raw['startDate'];
    final rawNights = raw['currentNights'];
    if (rawDate is! String || rawNights is! int) return null;
    if (rawNights < minStepNights || rawNights > maxStepNights) return null;
    final parsed = StreakCalculator.parseDateKey(rawDate);
    if (parsed == null) return null;
    return RetinolRampUp(startDate: parsed, currentNights: rawNights);
  }
}
