import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';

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
    test('has expected defaults and round-trips JSON', () {
      const defaults = ReminderSettings();
      expect(defaults.morningEnabled, isFalse);
      expect(defaults.morningTime, const ReminderTime(hour: 7, minute: 30));
      expect(defaults.nightEnabled, isFalse);
      expect(defaults.nightTime, const ReminderTime(hour: 21, minute: 30));

      const custom = ReminderSettings(
        morningEnabled: true,
        morningTime: ReminderTime(hour: 8, minute: 15),
        nightEnabled: true,
        nightTime: ReminderTime(hour: 22, minute: 5),
      );
      expect(ReminderSettings.fromJson(custom.toJson()), custom);
    });
  });
}
