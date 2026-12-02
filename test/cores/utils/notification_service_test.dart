import 'package:am_pm/cores/utils/notification_service.dart';
import 'package:am_pm/features/track_product/domain/entities/expiry_reminder.dart';
import 'package:am_pm/features/track_product/presentation/ui/components/add_product_bm.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LocalNotificationService.computeExpiryFireTime', () {
    test('schedules at 09:00 local time on the reminder day', () {
      final now = DateTime(2026, 12, 1, 14, 30);

      expect(
        LocalNotificationService.computeExpiryFireTime(
          targetDate: DateTime(2026, 12, 20),
          reminderPeriod: const Duration(days: 7),
          now: now,
        ),
        DateTime(2026, 12, 13, 9, 0),
      );
      expect(
        LocalNotificationService.computeExpiryFireTime(
          targetDate: DateTime(2026, 12, 25),
          reminderPeriod: const Duration(days: 14),
          now: now,
        ),
        DateTime(2026, 12, 11, 9, 0),
      );
      expect(
        LocalNotificationService.computeExpiryFireTime(
          targetDate: DateTime(2027, 1, 10),
          reminderPeriod: const Duration(days: 30),
          now: now,
        ),
        DateTime(2026, 12, 11, 9, 0),
      );
    });

    test('fires today at 09:00 when reminder day is today and 09:00 has not passed', () {
      final fireTime = LocalNotificationService.computeExpiryFireTime(
        targetDate: DateTime(2026, 12, 8),
        reminderPeriod: const Duration(days: 7),
        now: DateTime(2026, 12, 1, 8, 59),
      );

      expect(fireTime, DateTime(2026, 12, 1, 9, 0));
    });

    test('returns null when reminder day is today and 09:00 has passed or equals now', () {
      expect(
        LocalNotificationService.computeExpiryFireTime(
          targetDate: DateTime(2026, 12, 8),
          reminderPeriod: const Duration(days: 7),
          now: DateTime(2026, 12, 1, 9, 0),
        ),
        isNull,
      );
      expect(
        LocalNotificationService.computeExpiryFireTime(
          targetDate: DateTime(2026, 12, 8),
          reminderPeriod: const Duration(days: 7),
          now: DateTime(2026, 12, 1, 10, 15),
        ),
        isNull,
      );
    });

    test('returns null when reminder day is in the past', () {
      final fireTime = LocalNotificationService.computeExpiryFireTime(
        targetDate: DateTime(2026, 12, 5),
        reminderPeriod: const Duration(days: 7),
        now: DateTime(2026, 12, 1, 8, 0),
      );

      expect(fireTime, isNull);
    });
  });

  group('Expiry reminder validation boundaries (isReminderValid & computeExpiryFireTime)', () {
    final today = DateTime(2026, 12, 2);
    final tomorrowNine = DateTime(2026, 12, 3, 9, 0);
    final todayNine = DateTime(2026, 12, 2, 9, 0);

    for (final entry in const <(ExpiryReminder, int)>[
      (ExpiryReminder.oneWeekBefore, 7),
      (ExpiryReminder.twoWeeksBefore, 14),
      (ExpiryReminder.oneMonthBefore, 30),
    ]) {
      final reminder = entry.$1;
      final days = entry.$2;
      final expiryTomorrowReminder = DateTime(today.year, today.month, today.day + days + 1);
      final expiryTodayReminder = DateTime(today.year, today.month, today.day + days);
      final expiryPastReminder = DateTime(today.year, today.month, today.day + days - 1);

      test('${reminder.value}: expiry ${days + 1} days away is valid at 00:30, 11:23, and 23:59', () {
        for (final now in [
          DateTime(2026, 12, 2, 0, 30),
          DateTime(2026, 12, 2, 11, 23),
          DateTime(2026, 12, 2, 23, 59),
        ]) {
          expect(
            LocalNotificationService.computeExpiryFireTime(
              targetDate: expiryTomorrowReminder,
              reminderPeriod: reminder.period,
              now: now,
            ),
            tomorrowNine,
          );
          expect(
            isReminderValid(
              reminder,
              expiryTomorrowReminder,
              showToast: false,
              now: now,
            ),
            isTrue,
          );
        }
      });

      test('${reminder.value}: expiry $days days away is valid at 08:00 (fires today 09:00) and invalid at 10:00', () {
        final beforeNine = DateTime(2026, 12, 2, 8, 0);
        final afterNine = DateTime(2026, 12, 2, 10, 0);

        expect(
          LocalNotificationService.computeExpiryFireTime(
            targetDate: expiryTodayReminder,
            reminderPeriod: reminder.period,
            now: beforeNine,
          ),
          todayNine,
        );
        expect(
          isReminderValid(
            reminder,
            expiryTodayReminder,
            showToast: false,
            now: beforeNine,
          ),
          isTrue,
        );

        expect(
          LocalNotificationService.computeExpiryFireTime(
            targetDate: expiryTodayReminder,
            reminderPeriod: reminder.period,
            now: afterNine,
          ),
          isNull,
        );
        expect(
          isReminderValid(
            reminder,
            expiryTodayReminder,
            showToast: false,
            now: afterNine,
          ),
          isFalse,
        );
      });

      test('${reminder.value}: expiry ${days - 1} days away is invalid', () {
        final morning = DateTime(2026, 12, 2, 8, 0);

        expect(
          LocalNotificationService.computeExpiryFireTime(
            targetDate: expiryPastReminder,
            reminderPeriod: reminder.period,
            now: morning,
          ),
          isNull,
        );
        expect(
          isReminderValid(
            reminder,
            expiryPastReminder,
            showToast: false,
            now: morning,
          ),
          isFalse,
        );
      });
    }
  });
}
