/// Standard period-after-opening (PAO) month choices shown on cosmetic jars.
const List<int> paoMonthChoices = [3, 6, 12, 18, 24, 36];

/// Adds [months] to the local calendar date of [date], stripping time-of-day
/// components and clamping the day to the last valid day of the target month
/// (e.g. 31 Jan + 1M -> 28 Feb, or 29 Feb in a leap year).
DateTime addMonthsClamped(DateTime date, int months) {
  final targetMonthStart = DateTime(date.year, date.month + months, 1);
  final lastDayOfTargetMonth =
      DateTime(targetMonthStart.year, targetMonthStart.month + 1, 0).day;
  final clampedDay =
      date.day <= lastDayOfTargetMonth ? date.day : lastDayOfTargetMonth;
  return DateTime(
    targetMonthStart.year,
    targetMonthStart.month,
    clampedDay,
  );
}
