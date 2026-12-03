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

  /// Highest milestone (7, 30 or 100 days) reached by [streak], else null.
  static int? milestoneFor(int streak) {
    if (streak >= 100) return 100;
    if (streak >= 30) return 30;
    if (streak >= 7) return 7;
    return null;
  }

  /// Parses a strict "yyyy-MM-dd" key into a local calendar [DateTime], or
  /// returns null if [key] is malformed or not a real calendar date.
  static DateTime? parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    if (parts[0].length != 4 || parts[1].length != 2 || parts[2].length != 2) {
      return null;
    }
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    final parsed = DateTime(year, month, day);
    if (dateKey(parsed) != key) return null;
    return parsed;
  }

  /// Returns the longest run of consecutive done days on or before [today].
  ///
  /// Uses the same rules as [current]:
  /// - Days in [doneDates] count as +1 (even if also in [skippedDates]).
  /// - Days in [skippedDates] neither increment nor break a run.
  /// - Any other missing calendar day resets the run.
  /// - An unfinished [today] does not break a run ending before [today].
  static int longestStreak(
    Set<String> doneDates,
    DateTime today, {
    Set<String> skippedDates = const {},
  }) {
    if (doneDates.isEmpty) return 0;

    final todayDate = DateTime(today.year, today.month, today.day);
    final sortedDone = <DateTime>[];
    for (final key in doneDates) {
      final parsed = parseDateKey(key);
      if (parsed != null && !parsed.isAfter(todayDate)) {
        sortedDone.add(parsed);
      }
    }
    if (sortedDone.isEmpty) return 0;
    sortedDone.sort();

    var best = 1;
    var run = 1;
    for (var i = 1; i < sortedDone.length; i++) {
      final prev = sortedDone[i - 1];
      final curr = sortedDone[i];
      if (curr == prev) continue;

      var bridged = true;
      var cursor = DateTime(prev.year, prev.month, prev.day + 1);
      while (cursor.isBefore(curr)) {
        if (!skippedDates.contains(dateKey(cursor))) {
          bridged = false;
          break;
        }
        cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
      }

      run = bridged ? run + 1 : 1;
      if (run > best) best = run;
    }
    return best;
  }
}
