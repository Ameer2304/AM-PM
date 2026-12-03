import 'package:am_pm/features/routine/domain/routine_models.dart';

const List<String> _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Plain-text version of the planned weekly [RoutinePlan] (Monday first):
/// one Morning and one Night line per weekday, then engine warnings under
/// "Notes". Ignores today's overrides and irritation mode by design.
String formatWeeklyPlan(RoutinePlan plan) {
  String steps(List<RoutineStep> list) => list.isEmpty
      ? '-'
      : list
          .map((s) => s.product.name.replaceAll(RegExp(r'\s+'), ' ').trim())
          .join(' > ');

  final lines = <String>['AM/PM weekly plan'];
  for (var weekday = 1; weekday <= 7; weekday++) {
    final day = plan.days[weekday];
    if (day == null) continue;
    final name = _weekdayNames[weekday - 1];
    lines.add('$name Morning: ${steps(day.am)}');
    lines.add('$name Night (${day.pmLabel}): ${steps(day.pm)}');
  }
  if (plan.warnings.isNotEmpty) {
    lines.add('');
    lines.add('Notes');
    for (final warning in plan.warnings) {
      lines.add('- ${warning.message}');
    }
  }
  return lines.join('\n');
}
