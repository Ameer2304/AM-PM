import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/history_calendar.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Done vs. active (non-excused, non-future) day counts for one weekday.
class WeekdayAdherence {
  final int weekday;
  final int doneDays;
  final int totalDays;

  const WeekdayAdherence({
    required this.weekday,
    required this.doneDays,
    required this.totalDays,
  });
}

/// Number of AM/PM slot check-offs recorded for a shelf product in a month.
class ProductUsageCount {
  final int productId;
  final String productName;
  final int count;

  const ProductUsageCount({
    required this.productId,
    required this.productName,
    required this.count,
  });
}

/// Non-expired shelf product expiring within the next 30 calendar days.
class UpcomingExpiryItem {
  final int productId;
  final String productName;
  final DateTime expiryDate;
  final int daysRemaining;

  const UpcomingExpiryItem({
    required this.productId,
    required this.productName,
    required this.expiryDate,
    required this.daysRemaining,
  });
}

/// Pure-Dart monthly adherence and shelf summary for the History screen.
class MonthlyAdherenceReport {
  final int year;
  final int month;
  final int trackedDays;
  final int doneDays;
  final int morningLoggedDays;
  final int nightLoggedDays;
  final Map<int, WeekdayAdherence> byWeekday;
  final List<ProductUsageCount> mostUsed;
  final List<ProductUsageCount> leastUsed;
  final List<UpcomingExpiryItem> upcomingExpiries;

  const MonthlyAdherenceReport({
    required this.year,
    required this.month,
    required this.trackedDays,
    required this.doneDays,
    required this.morningLoggedDays,
    required this.nightLoggedDays,
    required this.byWeekday,
    required this.mostUsed,
    required this.leastUsed,
    required this.upcomingExpiries,
  });
}

/// Builds a read-only [MonthlyAdherenceReport] from existing daily logs and
/// shelf products without altering storage, streaks, or routines.
class MonthlyReportBuilder {
  const MonthlyReportBuilder._();

  static const int upcomingExpiryWindowDays = 30;
  static const int maxUsageHighlights = 3;

  static MonthlyAdherenceReport build({
    required int year,
    required int month,
    required Map<String, DailyLogRecord> logs,
    required List<SkinCareProduct> products,
    Set<String> pausedDates = const {},
    Map<String, DaySlotOverrides> dayOverrides = const {},
    required DateTime today,
  }) {
    final todayDate = DateTime(today.year, today.month, today.day);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final firstLogged = HistoryCalendarBuilder.firstLoggedDate(logs, todayDate);

    var trackedDays = 0;
    var doneDays = 0;
    var morningLoggedDays = 0;
    var nightLoggedDays = 0;
    final weekdayDone = <int, int>{for (var w = 1; w <= 7; w++) w: 0};
    final weekdayTotal = <int, int>{for (var w = 1; w <= 7; w++) w: 0};
    final productCounts = <int, int>{};

    for (var day = 1; day <= daysInMonth; day++) {
      final date = DateTime(year, month, day);
      if (date.isAfter(todayDate)) break;
      final key = StreakCalculator.dateKey(date);
      final record = logs[key];
      final override = dayOverrides[key];
      final isSkippedAll = override != null &&
          override.isMorningSkipped &&
          override.isNightSkipped;
      final isPaused = pausedDates.contains(key);

      if (record != null) {
        if (record.amCheckedIds.isNotEmpty) {
          morningLoggedDays++;
          for (final id in record.amCheckedIds) {
            productCounts[id] = (productCounts[id] ?? 0) + 1;
          }
        }
        if (record.pmCheckedIds.isNotEmpty) {
          nightLoggedDays++;
          for (final id in record.pmCheckedIds) {
            productCounts[id] = (productCounts[id] ?? 0) + 1;
          }
        }
      }

      final isBeforeStart =
          firstLogged == null || date.isBefore(firstLogged);
      final hasActivity = record != null &&
          (record.done ||
              record.amCheckedIds.isNotEmpty ||
              record.pmCheckedIds.isNotEmpty);

      if ((!isBeforeStart || hasActivity) && !isPaused && !isSkippedAll) {
        trackedDays++;
        weekdayTotal[date.weekday] = weekdayTotal[date.weekday]! + 1;
        if (record?.done == true) {
          doneDays++;
          weekdayDone[date.weekday] = weekdayDone[date.weekday]! + 1;
        }
      }
    }

    final byWeekday = <int, WeekdayAdherence>{
      for (var w = 1; w <= 7; w++)
        w: WeekdayAdherence(
          weekday: w,
          doneDays: weekdayDone[w]!,
          totalDays: weekdayTotal[w]!,
        ),
    };

    // Product usage counts over currently-owned shelf products.
    final ownedUsage = products
        .map(
          (p) => ProductUsageCount(
            productId: p.id,
            productName: p.name,
            count: productCounts[p.id] ?? 0,
          ),
        )
        .toList();

    final usedDesc = ownedUsage.where((u) => u.count > 0).toList()
      ..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : a.productId.compareTo(b.productId);
      });
    final mostUsed = usedDesc.take(maxUsageHighlights).toList();

    final leastCandidates = products
        .where((p) {
          if (p.expiryDate == null) return true;
          final exp = DateTime(
            p.expiryDate!.year,
            p.expiryDate!.month,
            p.expiryDate!.day,
          );
          return !exp.isBefore(todayDate);
        })
        .map(
          (p) => ProductUsageCount(
            productId: p.id,
            productName: p.name,
            count: productCounts[p.id] ?? 0,
          ),
        )
        .toList()
      ..sort((a, b) {
        final byCount = a.count.compareTo(b.count);
        return byCount != 0 ? byCount : a.productId.compareTo(b.productId);
      });
    final leastUsed = leastCandidates.take(maxUsageHighlights).toList();

    // Upcoming expiries within 0..30 calendar days from today.
    final upcoming = <UpcomingExpiryItem>[];
    for (final p in products) {
      if (p.expiryDate == null) continue;
      final exp = DateTime(
        p.expiryDate!.year,
        p.expiryDate!.month,
        p.expiryDate!.day,
      );
      final diff = exp.difference(todayDate).inDays;
      if (diff >= 0 && diff <= upcomingExpiryWindowDays) {
        upcoming.add(
          UpcomingExpiryItem(
            productId: p.id,
            productName: p.name,
            expiryDate: exp,
            daysRemaining: diff,
          ),
        );
      }
    }
    upcoming.sort((a, b) {
      final byDays = a.daysRemaining.compareTo(b.daysRemaining);
      return byDays != 0 ? byDays : a.productId.compareTo(b.productId);
    });

    return MonthlyAdherenceReport(
      year: year,
      month: month,
      trackedDays: trackedDays,
      doneDays: doneDays,
      morningLoggedDays: morningLoggedDays,
      nightLoggedDays: nightLoggedDays,
      byWeekday: Map<int, WeekdayAdherence>.unmodifiable(byWeekday),
      mostUsed: List<ProductUsageCount>.unmodifiable(mostUsed),
      leastUsed: List<ProductUsageCount>.unmodifiable(leastUsed),
      upcomingExpiries: List<UpcomingExpiryItem>.unmodifiable(upcoming),
    );
  }
}
