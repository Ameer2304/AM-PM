/// Pure Dart helper for formatting calendar date keys and computing streaks.
class StreakCalculator {
  const StreakCalculator._();

  /// Formats [date] as "yyyy-MM-dd" using its local calendar year, month, day.
  static String dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Returns the number of consecutive done days ending on [today].
  ///
  /// If [today] is neither done nor skipped, counts backward starting from
  /// yesterday so an active streak does not show as broken mid-day.
  /// Days in [skippedDates] neither increment nor break the streak.
  /// Any other missing calendar day breaks the streak.
  static int current(
    Set<String> doneDates,
    DateTime today, {
    Set<String> skippedDates = const {},
  }) {
    if (doneDates.isEmpty) return 0;

    var cursor = DateTime(today.year, today.month, today.day);
    final todayKey = dateKey(cursor);
    if (!doneDates.contains(todayKey) && !skippedDates.contains(todayKey)) {
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }

    var streak = 0;
    while (true) {
      final key = dateKey(cursor);
      if (doneDates.contains(key)) {
        streak++;
      } else if (!skippedDates.contains(key)) {
        break;
      }
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }
}
