import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/cores/utils/notification_service.dart';
import 'package:am_pm/cores/utils/session_manager.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

class _InMemoryStore implements KeyValueStore {
  final Map<String, dynamic> _data = {};
  bool throwOnWrite = false;

  @override
  dynamic getRaw(String key) => _data[key];

  @override
  Iterable<dynamic> get keys => _data.keys;

  @override
  Future<void> putRaw(String key, dynamic value) async {
    if (throwOnWrite) throw StateError('Simulated write error');
    _data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    _data.remove(key);
  }
}

DayRoutine _sampleDayRoutine() {
  final cleanser = SkinCareProduct(
    id: 101,
    name: 'Gentle Cleanser',
    type: ProductType.cleanser,
    useTime: UseTime.both,
  );
  final spf = SkinCareProduct(
    id: 102,
    name: 'Daily SPF 50',
    type: ProductType.sunscreen,
    useTime: UseTime.am,
  );
  final moisturizer = SkinCareProduct(
    id: 103,
    name: 'Barrier Cream',
    type: ProductType.moisturizer,
    useTime: UseTime.pm,
  );
  return DayRoutine(
    am: [
      RoutineStep(product: cleanser, type: ProductType.cleanser),
      RoutineStep(product: spf, type: ProductType.sunscreen),
    ],
    pm: [
      RoutineStep(product: cleanser, type: ProductType.cleanser),
      RoutineStep(product: moisturizer, type: ProductType.moisturizer),
    ],
    pmLabel: 'Rest night',
  );
}

void main() {
  group('RoutineNotificationActions.parseActionId', () {
    test('parses Done and Snooze action IDs', () {
      expect(
        RoutineNotificationActions.parseActionId(
          RoutineNotificationActions.doneActionId,
        ),
        RoutineNotificationAction.done,
      );
      expect(
        RoutineNotificationActions.parseActionId(
          RoutineNotificationActions.snoozeActionId,
        ),
        RoutineNotificationAction.snooze,
      );
    });

    test('returns null for unknown, empty, or null action IDs', () {
      expect(RoutineNotificationActions.parseActionId(null), isNull);
      expect(RoutineNotificationActions.parseActionId(''), isNull);
      expect(RoutineNotificationActions.parseActionId('routine_skip'), isNull);
    });
  });

  group('RoutineNotificationActions.slotFromPayload', () {
    test('parses 1.4.1 and 1.5.0 routine payloads', () {
      expect(
        RoutineNotificationActions.slotFromPayload('routine:morning'),
        WidgetSlot.morning,
      );
      expect(
        RoutineNotificationActions.slotFromPayload('routine:night'),
        WidgetSlot.night,
      );
      expect(
        RoutineNotificationActions.slotFromPayload('routine:morning:v2'),
        WidgetSlot.morning,
      );
      expect(
        RoutineNotificationActions.slotFromPayload('routine:night:v2'),
        WidgetSlot.night,
      );
    });

    test('returns null for expiry and unknown payloads without breaking tab routing', () {
      expect(
        RoutineNotificationActions.slotFromPayload('product:expiry'),
        isNull,
      );
      expect(RoutineNotificationActions.slotFromPayload('routine'), isNull);
      expect(RoutineNotificationActions.slotFromPayload(''), isNull);
      expect(RoutineNotificationActions.slotFromPayload(null), isNull);

      // Existing 1.4.1 body-tap navigation stays intact.
      expect(
        LocalNotificationService.targetTabForPayload('routine:morning'),
        0,
      );
      expect(
        LocalNotificationService.targetTabForPayload('routine:night'),
        0,
      );
      expect(
        LocalNotificationService.targetTabForPayload('product:expiry'),
        2,
      );
    });
  });

  group('RoutineNotificationActions snooze IDs and fire time', () {
    test('snooze IDs never collide with weekly routine IDs or product IDs', () {
      final weeklyIds = ReminderMessageBuilder.allReminderIds().toSet();
      final morningSnooze =
          RoutineNotificationActions.snoozeNotificationId(WidgetSlot.morning);
      final nightSnooze =
          RoutineNotificationActions.snoozeNotificationId(WidgetSlot.night);

      expect(morningSnooze, 2147483100);
      expect(nightSnooze, 2147483101);
      expect(morningSnooze, isNot(nightSnooze));

      for (final id in RoutineNotificationActions.allSnoozeIds()) {
        expect(weeklyIds.contains(id), isFalse);
        expect(id, greaterThan(SkinCareProduct.maxProductId));
        expect(id, lessThanOrEqualTo(0x7fffffff));
      }
    });

    test('second snooze for the same slot reuses the same ID (replaces first)', () {
      final first =
          RoutineNotificationActions.snoozeNotificationId(WidgetSlot.morning);
      final second =
          RoutineNotificationActions.snoozeNotificationId(WidgetSlot.morning);
      expect(second, first);
    });

    test('parseWeeklyReminderId maps all 14 weekly IDs and rejects snooze IDs', () {
      for (var weekday = 1; weekday <= 7; weekday++) {
        final amId = ReminderMessageBuilder.notificationId(
          weekday: weekday,
          slot: ReminderMessageBuilder.morningSlot,
        );
        final pmId = ReminderMessageBuilder.notificationId(
          weekday: weekday,
          slot: ReminderMessageBuilder.nightSlot,
        );
        expect(
          RoutineNotificationActions.parseWeeklyReminderId(amId),
          (weekday: weekday, slot: WidgetSlot.morning),
        );
        expect(
          RoutineNotificationActions.parseWeeklyReminderId(pmId),
          (weekday: weekday, slot: WidgetSlot.night),
        );
      }

      expect(
        RoutineNotificationActions.parseWeeklyReminderId(2147483100),
        isNull,
      );
      expect(
        RoutineNotificationActions.parseWeeklyReminderId(2147483101),
        isNull,
      );
      expect(
        RoutineNotificationActions.parseWeeklyReminderId(2147483001),
        isNull,
      );
      expect(
        RoutineNotificationActions.parseWeeklyReminderId(2147483016),
        isNull,
      );
    });

    test('snoozeFireTime adds exactly 15 minutes', () {
      final now = DateTime(2026, 12, 2, 23, 50);
      expect(
        RoutineNotificationActions.snoozeFireTime(now),
        DateTime(2026, 12, 3, 0, 5),
      );
    });
  });

  group('RoutineNotificationActions.shouldScheduleSnooze', () {
    final dayRoutine = _sampleDayRoutine();
    final now = DateTime(2026, 12, 2, 7, 30);
    final todayKey = StreakCalculator.dateKey(now);

    test('allows snooze when not paused and slot is not done', () {
      final allowed = RoutineNotificationActions.shouldScheduleSnooze(
        settings: const ReminderSettings(morningEnabled: true),
        logs: {
          todayKey: const DailyLogRecord(amCheckedIds: {101}), // partial
        },
        now: now,
        slot: WidgetSlot.morning,
        dayRoutine: dayRoutine,
      );
      expect(allowed, isTrue);
    });

    test('blocks snooze when reminders are paused', () {
      final pausedSettings = ReminderSettings(
        morningEnabled: true,
        pausedUntil: DateTime(2026, 12, 5),
      );
      final allowed = RoutineNotificationActions.shouldScheduleSnooze(
        settings: pausedSettings,
        logs: const {},
        now: now,
        slot: WidgetSlot.morning,
        dayRoutine: dayRoutine,
      );
      expect(allowed, isFalse);
    });

    test('blocks snooze when slot is already marked done', () {
      final allowed = RoutineNotificationActions.shouldScheduleSnooze(
        settings: const ReminderSettings(morningEnabled: true),
        logs: {
          todayKey: const DailyLogRecord(amCheckedIds: {101, 102}),
        },
        now: now,
        slot: WidgetSlot.morning,
        dayRoutine: dayRoutine,
      );
      expect(allowed, isFalse);
    });

    test('allows night snooze even if morning is done', () {
      final allowed = RoutineNotificationActions.shouldScheduleSnooze(
        settings: const ReminderSettings(nightEnabled: true),
        logs: {
          todayKey: const DailyLogRecord(amCheckedIds: {101, 102}),
        },
        now: DateTime(2026, 12, 2, 21, 30),
        slot: WidgetSlot.night,
        dayRoutine: dayRoutine,
      );
      expect(allowed, isTrue);
    });

    test('blocks snooze when slot has no planned steps', () {
      const emptyDay = DayRoutine(
        am: [],
        pm: [],
        pmLabel: 'Rest night',
      );
      final allowed = RoutineNotificationActions.shouldScheduleSnooze(
        settings: const ReminderSettings(morningEnabled: true),
        logs: const {},
        now: now,
        slot: WidgetSlot.morning,
        dayRoutine: emptyDay,
      );
      expect(allowed, isFalse);
    });
  });

  group('DailyLogNotifier snooze cancellation on Done', () {
    test('toggleStep cancels pending snooze only when today slot completes', () async {
      final store = _InMemoryStore();
      final cancelledIds = <int>[];
      final notifier = DailyLogNotifier(
        SessionManager(store: store),
        cancelNotification: (id) async => cancelledIds.add(id),
      );
      final today = DateTime.now();
      final dayRoutine = _sampleDayRoutine();

      // Check 1 of 2 AM steps -> snooze NOT cancelled yet.
      await notifier.toggleStep(
        date: today,
        isMorning: true,
        productId: 101,
        dayRoutine: dayRoutine,
      );
      expect(cancelledIds, isEmpty);

      // Check 2 of 2 AM steps -> morning snooze cancelled.
      await notifier.toggleStep(
        date: today,
        isMorning: true,
        productId: 102,
        dayRoutine: dayRoutine,
      );
      expect(
        cancelledIds,
        [RoutineNotificationActions.snoozeNotificationId(WidgetSlot.morning)],
      );
    });

    test('markSlotDone cancels pending snooze on success and keeps it on write failure', () async {
      final store = _InMemoryStore();
      final cancelledIds = <int>[];
      final notifier = DailyLogNotifier(
        SessionManager(store: store),
        cancelNotification: (id) async => cancelledIds.add(id),
      );
      final today = DateTime.now();
      final dayRoutine = _sampleDayRoutine();

      // Write failure must not cancel snooze or crash.
      store.throwOnWrite = true;
      final failed = await notifier.markSlotDone(
        date: today,
        slot: WidgetSlot.night,
        dayRoutine: dayRoutine,
      );
      expect(failed, isFalse);
      expect(cancelledIds, isEmpty);

      // Successful write cancels night snooze.
      store.throwOnWrite = false;
      final saved = await notifier.markSlotDone(
        date: today,
        slot: WidgetSlot.night,
        dayRoutine: dayRoutine,
      );
      expect(saved, isTrue);
      expect(
        cancelledIds,
        [RoutineNotificationActions.snoozeNotificationId(WidgetSlot.night)],
      );
    });
  });

  group('LocalNotificationService.routineReminderActions', () {
    test('defines Done (manual cancel on save) and Snooze 15 min without UI', () {
      const actions = LocalNotificationService.routineReminderActions;
      expect(actions.length, 2);

      expect(actions[0].id, RoutineNotificationActions.doneActionId);
      expect(actions[0].title, 'Done');
      expect(actions[0].showsUserInterface, isFalse);
      expect(actions[0].cancelNotification, isFalse);

      expect(actions[1].id, RoutineNotificationActions.snoozeActionId);
      expect(actions[1].title, 'Snooze 15 min');
      expect(actions[1].showsUserInterface, isFalse);
      expect(actions[1].cancelNotification, isTrue);
    });
  });
}
