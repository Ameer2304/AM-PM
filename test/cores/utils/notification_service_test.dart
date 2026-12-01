import 'package:am_pm/cores/utils/notification_service.dart';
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
}
