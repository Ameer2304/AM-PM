import 'dart:convert';

import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AMPM-046 Weekend reminder times & quiet hours', () {
    test('uses weekend times on Saturday and Sunday only when enabled', () {
      const settings = ReminderSettings(
        morningTime: ReminderTime(hour: 7, minute: 30),
        nightTime: ReminderTime(hour: 21, minute: 30),
        weekendTimesEnabled: true,
        weekendMorningTime: ReminderTime(hour: 9, minute: 30),
        weekendNightTime: ReminderTime(hour: 22, minute: 15),
      );

      expect(
        settings.effectiveTimeFor(weekday: DateTime.monday, isMorning: true),
        const ReminderTime(hour: 7, minute: 30),
      );
      expect(
        settings.effectiveTimeFor(weekday: DateTime.friday, isMorning: false),
        const ReminderTime(hour: 21, minute: 30),
      );
      expect(
        settings.effectiveTimeFor(weekday: DateTime.saturday, isMorning: true),
        const ReminderTime(hour: 9, minute: 30),
      );
      expect(
        settings.effectiveTimeFor(weekday: DateTime.sunday, isMorning: false),
        const ReminderTime(hour: 22, minute: 15),
      );
    });

    test('handles overnight and daytime quiet hours and defers to end time', () {
      const overnight = ReminderSettings(
        quietHoursEnabled: true,
        quietHoursStart: ReminderTime(hour: 23, minute: 0),
        quietHoursEnd: ReminderTime(hour: 7, minute: 0),
      );

      expect(overnight.isInQuietHours(const ReminderTime(hour: 23, minute: 0)),
          isTrue);
      expect(overnight.isInQuietHours(const ReminderTime(hour: 2, minute: 30)),
          isTrue);
      expect(overnight.isInQuietHours(const ReminderTime(hour: 6, minute: 59)),
          isTrue);
      expect(overnight.isInQuietHours(const ReminderTime(hour: 7, minute: 0)),
          isFalse);
      expect(overnight.isInQuietHours(const ReminderTime(hour: 22, minute: 59)),
          isFalse);
      expect(
        overnight.resolveTimeOutsideQuietHours(
          const ReminderTime(hour: 6, minute: 30),
        ),
        const ReminderTime(hour: 7, minute: 0),
      );

      const daytime = ReminderSettings(
        quietHoursEnabled: true,
        quietHoursStart: ReminderTime(hour: 13, minute: 0),
        quietHoursEnd: ReminderTime(hour: 15, minute: 0),
      );
      expect(daytime.isInQuietHours(const ReminderTime(hour: 14, minute: 0)),
          isTrue);
      expect(daytime.isInQuietHours(const ReminderTime(hour: 15, minute: 0)),
          isFalse);
    });

    test('round-trips weekend and quiet hours through BackupCodec and rejects bad types', () {
      const settings = ReminderSettings(
        weekendTimesEnabled: true,
        weekendMorningTime: ReminderTime(hour: 9, minute: 15),
        weekendNightTime: ReminderTime(hour: 22, minute: 30),
        quietHoursEnabled: true,
        quietHoursStart: ReminderTime(hour: 23, minute: 15),
        quietHoursEnd: ReminderTime(hour: 6, minute: 45),
      );

      final encoded = BackupCodec.encode(
        BackupData(
          exportedAt: DateTime(2026, 12, 7, 10, 0),
          appVersion: '1.16.0',
          products: const [],
          dailyLogs: const {},
          reminderSettings: settings,
          themeMode: 'system',
        ),
      );
      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      expect((decoded as BackupDecodeSuccess).data.reminderSettings, settings);

      final raw = jsonDecode(encoded) as Map<String, dynamic>;
      final rem = (raw['data'] as Map<String, dynamic>)['reminderSettings']
          as Map<String, dynamic>;
      rem['quietHoursStart'] = {'hour': 99, 'minute': 0};
      expect(BackupCodec.decode(jsonEncode(raw)), isA<BackupDecodeError>());
    });
  });
}
