import 'package:am_pm/features/reminders/data/routine_reminder_service.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

RoutineStep _step(int id, String name, ProductType type) {
  return RoutineStep(
    product: SkinCareProduct(
      id: id,
      name: name,
      type: type,
    ),
    type: type,
  );
}

void main() {
  setUpAll(() {
    tz_data.initializeTimeZones();
  });

  group('ReminderMessageBuilder', () {
    test('builds morning title and steps joined with " > "', () {
      final day = DayRoutine(
        am: [
          _step(1, 'Gentle Cleanser', ProductType.cleanser),
          _step(2, 'Niacinamide Serum', ProductType.serum),
          _step(3, 'Centella Moisturizer', ProductType.moisturizer),
          _step(4, 'Daily Sunscreen', ProductType.sunscreen),
        ],
        pm: const [],
        pmLabel: 'Rest night',
      );

      final message = ReminderMessageBuilder.build(
        dayRoutine: day,
        isMorning: true,
      );

      expect(message, isNotNull);
      expect(message!.title, 'Morning routine');
      expect(
        message.body,
        'Gentle Cleanser > Niacinamide Serum > Centella Moisturizer > Daily Sunscreen',
      );
    });

    test('builds night title with pmLabel and steps joined with " > "', () {
      final retinolDay = DayRoutine(
        am: const [],
        pm: [
          _step(1, 'Gentle Cleanser', ProductType.cleanser),
          _step(2, 'Retinol Night Treatment', ProductType.treatment),
          _step(3, 'Centella Moisturizer', ProductType.moisturizer),
        ],
        pmLabel: 'Retinol night',
      );

      final message = ReminderMessageBuilder.build(
        dayRoutine: retinolDay,
        isMorning: false,
      );

      expect(message, isNotNull);
      expect(message!.title, 'Night routine: Retinol night');
      expect(
        message.body,
        'Gentle Cleanser > Retinol Night Treatment > Centella Moisturizer',
      );
    });

    test('returns null when the slot has no steps', () {
      const emptyDay = DayRoutine(
        am: [],
        pm: [],
        pmLabel: 'Rest night',
      );

      expect(
        ReminderMessageBuilder.build(dayRoutine: emptyDay, isMorning: true),
        isNull,
      );
      expect(
        ReminderMessageBuilder.build(dayRoutine: emptyDay, isMorning: false),
        isNull,
      );
    });

    test('uses fixed non-colliding notification IDs for weekdays 1..7 and slots 0..1', () {
      expect(
        ReminderMessageBuilder.notificationId(
          weekday: DateTime.monday,
          slot: ReminderMessageBuilder.morningSlot,
        ),
        2147483002,
      );
      expect(
        ReminderMessageBuilder.notificationId(
          weekday: DateTime.monday,
          slot: ReminderMessageBuilder.nightSlot,
        ),
        2147483003,
      );
      expect(
        ReminderMessageBuilder.notificationId(
          weekday: DateTime.sunday,
          slot: ReminderMessageBuilder.nightSlot,
        ),
        2147483015,
      );

      final allIds = ReminderMessageBuilder.allReminderIds();
      expect(allIds.length, 14);
      expect(allIds.toSet().length, 14);
    });
  });

  group('ReminderSettings', () {
    test('has expected defaults and round-trips JSON including pause state', () {
      const defaults = ReminderSettings();
      expect(defaults.morningEnabled, isFalse);
      expect(defaults.morningTime, const ReminderTime(hour: 7, minute: 30));
      expect(defaults.nightEnabled, isFalse);
      expect(defaults.nightTime, const ReminderTime(hour: 21, minute: 30));
      expect(defaults.pausedUntil, isNull);
      expect(defaults.pausedDates, isEmpty);

      final custom = ReminderSettings(
        morningEnabled: true,
        morningTime: const ReminderTime(hour: 8, minute: 15),
        nightEnabled: true,
        nightTime: const ReminderTime(hour: 22, minute: 5),
        pausedUntil: DateTime(2026, 12, 1),
        pausedDates: const {'2026-11-28', '2026-11-29', '2026-11-30'},
      );
      expect(ReminderSettings.fromJson(custom.toJson()), custom);
      expect(custom.isPausedOn(DateTime(2026, 11, 28, 23, 59)), isTrue);
      expect(custom.isPausedOn(DateTime(2026, 11, 30, 12, 0)), isTrue);
      expect(custom.isPausedOn(DateTime(2026, 12, 1, 0, 0)), isFalse);
    });
  });

  group('RoutineReminderService.nextInstanceOfWeekdayAndTime', () {
    late tz.Location location;
    // Saturday 2026-11-28 08:00 (after 07:30 morning, before 21:30 night)
    late tz.TZDateTime now;

    setUp(() {
      location = tz.getLocation('Asia/Kuala_Lumpur');
      now = tz.TZDateTime(location, 2026, 11, 28, 8, 0);
    });

    test('pause ending today fires future slots today and past slots next week', () {
      final pauseEndsToday = DateTime(2026, 11, 28);

      // Morning 07:30 already passed at 08:00 -> next Saturday
      expect(
        RoutineReminderService.nextInstanceOfWeekdayAndTime(
          weekday: DateTime.saturday,
          hour: 7,
          minute: 30,
          now: now,
          notBeforeDate: pauseEndsToday,
        ),
        tz.TZDateTime(location, 2026, 12, 5, 7, 30),
      );

      // Night 21:30 still ahead today -> fires tonight
      expect(
        RoutineReminderService.nextInstanceOfWeekdayAndTime(
          weekday: DateTime.saturday,
          hour: 21,
          minute: 30,
          now: now,
          notBeforeDate: pauseEndsToday,
        ),
        tz.TZDateTime(location, 2026, 11, 28, 21, 30),
      );

      // Sunday morning -> tomorrow
      expect(
        RoutineReminderService.nextInstanceOfWeekdayAndTime(
          weekday: DateTime.sunday,
          hour: 7,
          minute: 30,
          now: now,
          notBeforeDate: pauseEndsToday,
        ),
        tz.TZDateTime(location, 2026, 11, 29, 7, 30),
      );
    });

    test('pause ending tomorrow skips today and covers every weekday and slot', () {
      final pauseEndsTomorrow = DateTime(2026, 11, 29);
      final floor = tz.TZDateTime(location, 2026, 11, 29);
      final ceiling = tz.TZDateTime(location, 2026, 12, 6);

      for (var weekday = 1; weekday <= 7; weekday++) {
        for (final (hour, minute) in const [(7, 30), (21, 30)]) {
          final fire = RoutineReminderService.nextInstanceOfWeekdayAndTime(
            weekday: weekday,
            hour: hour,
            minute: minute,
            now: now,
            notBeforeDate: pauseEndsTomorrow,
          );
          expect(fire.weekday, weekday);
          expect(fire.hour, hour);
          expect(fire.minute, minute);
          expect(fire.isBefore(floor), isFalse);
          expect(fire.isBefore(ceiling), isTrue);
          expect(fire.isAfter(now), isTrue);
        }
      }

      // Today's Saturday night slot must NOT fire today during the pause
      expect(
        RoutineReminderService.nextInstanceOfWeekdayAndTime(
          weekday: DateTime.saturday,
          hour: 21,
          minute: 30,
          now: now,
          notBeforeDate: pauseEndsTomorrow,
        ),
        tz.TZDateTime(location, 2026, 12, 5, 21, 30),
      );
      expect(
        RoutineReminderService.nextInstanceOfWeekdayAndTime(
          weekday: DateTime.sunday,
          hour: 7,
          minute: 30,
          now: now,
          notBeforeDate: pauseEndsTomorrow,
        ),
        tz.TZDateTime(location, 2026, 11, 29, 7, 30),
      );
    });

    test('pause ending in 10 days schedules every weekday and slot in the first post-pause week', () {
      // Saturday 2026-11-28 + 10 days = Tuesday 2026-12-08
      final pauseEndsIn10Days = DateTime(2026, 12, 8);
      final floor = tz.TZDateTime(location, 2026, 12, 8);
      final ceiling = tz.TZDateTime(location, 2026, 12, 15);

      for (var weekday = 1; weekday <= 7; weekday++) {
        for (final (hour, minute) in const [(7, 30), (21, 30)]) {
          final fire = RoutineReminderService.nextInstanceOfWeekdayAndTime(
            weekday: weekday,
            hour: hour,
            minute: minute,
            now: now,
            notBeforeDate: pauseEndsIn10Days,
          );
          expect(fire.weekday, weekday);
          expect(fire.hour, hour);
          expect(fire.minute, minute);
          expect(fire.isBefore(floor), isFalse);
          expect(fire.isBefore(ceiling), isTrue);
        }
      }

      // Tuesday (resume day) fires on 2026-12-08; Monday (day before) fires on 2026-12-14
      expect(
        RoutineReminderService.nextInstanceOfWeekdayAndTime(
          weekday: DateTime.tuesday,
          hour: 7,
          minute: 30,
          now: now,
          notBeforeDate: pauseEndsIn10Days,
        ),
        tz.TZDateTime(location, 2026, 12, 8, 7, 30),
      );
      expect(
        RoutineReminderService.nextInstanceOfWeekdayAndTime(
          weekday: DateTime.monday,
          hour: 21,
          minute: 30,
          now: now,
          notBeforeDate: pauseEndsIn10Days,
        ),
        tz.TZDateTime(location, 2026, 12, 14, 21, 30),
      );
    });
  });
}
