import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/cores/utils/notification_service.dart';
import 'package:am_pm/cores/utils/session_manager.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_engine.dart';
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

      final morningOverride =
          RoutineNotificationActions.overrideOneShotNotificationId(
        WidgetSlot.morning,
      );
      final nightOverride =
          RoutineNotificationActions.overrideOneShotNotificationId(
        WidgetSlot.night,
      );
      expect(morningOverride, 2147483102);
      expect(nightOverride, 2147483103);
      expect(morningOverride, isNot(nightOverride));

      final snoozeIds = RoutineNotificationActions.allSnoozeIds().toSet();
      for (final id in RoutineNotificationActions.allOverrideOneShotIds()) {
        expect(weeklyIds.contains(id), isFalse);
        expect(snoozeIds.contains(id), isFalse);
        expect(RoutineNotificationActions.parseWeeklyReminderId(id), isNull);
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
        [
          RoutineNotificationActions.snoozeNotificationId(WidgetSlot.morning),
          RoutineNotificationActions.overrideOneShotNotificationId(
            WidgetSlot.morning,
          ),
          RoutineNotificationActions.followUpNotificationId(WidgetSlot.morning),
          RoutineNotificationActions.irritationOneShotNotificationId(
            dayIndex: 0,
            slot: WidgetSlot.morning,
          ),
        ],
      );
    });

    test('markSlotDone cancels pending snooze and override one-shot on success and keeps them on write failure', () async {
      final store = _InMemoryStore();
      final cancelledIds = <int>[];
      final notifier = DailyLogNotifier(
        SessionManager(store: store),
        cancelNotification: (id) async => cancelledIds.add(id),
      );
      final today = DateTime.now();
      final dayRoutine = _sampleDayRoutine();

      // Write failure must not cancel snooze/one-shot or crash.
      store.throwOnWrite = true;
      final failed = await notifier.markSlotDone(
        date: today,
        slot: WidgetSlot.night,
        dayRoutine: dayRoutine,
      );
      expect(failed, isFalse);
      expect(cancelledIds, isEmpty);

      // Successful write cancels night snooze, override one-shot, and day-0 mode one-shot.
      store.throwOnWrite = false;
      final saved = await notifier.markSlotDone(
        date: today,
        slot: WidgetSlot.night,
        dayRoutine: dayRoutine,
      );
      expect(saved, isTrue);
      expect(
        cancelledIds,
        [
          RoutineNotificationActions.snoozeNotificationId(WidgetSlot.night),
          RoutineNotificationActions.overrideOneShotNotificationId(
            WidgetSlot.night,
          ),
          RoutineNotificationActions.followUpNotificationId(WidgetSlot.night),
          RoutineNotificationActions.irritationOneShotNotificationId(
            dayIndex: 0,
            slot: WidgetSlot.night,
          ),
        ],
      );
    });
  });

  group('RoutineNotificationActions.decideSlotSchedule', () {
    const plannedMsg = ReminderMessage(
      title: 'Night routine: AHA night',
      body: 'Gentle Cleanser > AHA Toner > Moisturizer',
    );
    const swappedMsg = ReminderMessage(
      title: 'Night routine: Retinol night',
      body: 'Gentle Cleanser > Retinol Treatment > Moisturizer',
    );
    const activeSkippedMsg = ReminderMessage(
      title: 'Night routine: Rest night',
      body: 'Gentle Cleanser > Moisturizer',
    );

    test('disabled slot or empty weekly plan on non-override day schedules nothing', () {
      expect(
        RoutineNotificationActions.decideSlotSchedule(
          slotEnabled: false,
          isPaused: false,
          isTodayWeekday: true,
          timeHasPassedToday: false,
          todayOverride: SlotOverride.swapRetinol,
          weeklyMessage: plannedMsg,
          effectiveTodayMessage: swappedMsg,
        ),
        const SlotReminderDecision(weeklyAction: WeeklyAlarmAction.none),
      );

      expect(
        RoutineNotificationActions.decideSlotSchedule(
          slotEnabled: true,
          isPaused: false,
          isTodayWeekday: false,
          timeHasPassedToday: false,
          todayOverride: null,
          weeklyMessage: null,
          effectiveTodayMessage: null,
        ),
        const SlotReminderDecision(weeklyAction: WeeklyAlarmAction.none),
      );
    });

    test('non-today weekdays and planned/undone today keep normal weekly alarm with no one-shot', () {
      for (final isToday in [false, true]) {
        for (final timePassed in [false, true]) {
          expect(
            RoutineNotificationActions.decideSlotSchedule(
              slotEnabled: true,
              isPaused: false,
              isTodayWeekday: isToday,
              timeHasPassedToday: timePassed,
              todayOverride: null,
              weeklyMessage: plannedMsg,
              effectiveTodayMessage: isToday ? plannedMsg : null,
            ),
            const SlotReminderDecision(
              weeklyAction: WeeklyAlarmAction.normal,
              oneShotMessage: null,
            ),
          );
        }
      }
    });

    test('paused reminders never schedule a one-shot for any override state', () {
      for (final override in [null, ...SlotOverride.values]) {
        for (final timePassed in [false, true]) {
          expect(
            RoutineNotificationActions.decideSlotSchedule(
              slotEnabled: true,
              isPaused: true,
              isTodayWeekday: true,
              timeHasPassedToday: timePassed,
              todayOverride: override,
              weeklyMessage: plannedMsg,
              effectiveTodayMessage:
                  override == SlotOverride.skipSlot ? null : swappedMsg,
            ),
            const SlotReminderDecision(
              weeklyAction: WeeklyAlarmAction.normal,
              oneShotMessage: null,
            ),
          );
        }
      }
    });

    test('skipSlot delays weekly alarm before time and leaves normal next-week alarm after time', () {
      expect(
        RoutineNotificationActions.decideSlotSchedule(
          slotEnabled: true,
          isPaused: false,
          isTodayWeekday: true,
          timeHasPassedToday: false,
          todayOverride: SlotOverride.skipSlot,
          weeklyMessage: plannedMsg,
          effectiveTodayMessage: null,
        ),
        const SlotReminderDecision(
          weeklyAction: WeeklyAlarmAction.delayToNextWeek,
          oneShotMessage: null,
        ),
      );

      expect(
        RoutineNotificationActions.decideSlotSchedule(
          slotEnabled: true,
          isPaused: false,
          isTodayWeekday: true,
          timeHasPassedToday: true,
          todayOverride: SlotOverride.skipSlot,
          weeklyMessage: plannedMsg,
          effectiveTodayMessage: null,
        ),
        const SlotReminderDecision(
          weeklyAction: WeeklyAlarmAction.normal,
          oneShotMessage: null,
        ),
      );
    });

    test('swaps and skipActive before time delay planned weekly alarm and emit one-shot when text differs', () {
      for (final override in [
        SlotOverride.swapRest,
        SlotOverride.swapRetinol,
        SlotOverride.swapAha,
        SlotOverride.swapMask,
        SlotOverride.skipActive,
      ]) {
        final effective =
            override == SlotOverride.skipActive ? activeSkippedMsg : swappedMsg;
        expect(
          RoutineNotificationActions.decideSlotSchedule(
            slotEnabled: true,
            isPaused: false,
            isTodayWeekday: true,
            timeHasPassedToday: false,
            todayOverride: override,
            weeklyMessage: plannedMsg,
            effectiveTodayMessage: effective,
          ),
          SlotReminderDecision(
            weeklyAction: WeeklyAlarmAction.delayToNextWeek,
            oneShotMessage: effective,
          ),
        );
      }
    });

    test('swaps and skipActive after time passed do nothing extra (normal weekly alarm, no one-shot)', () {
      for (final override in [
        SlotOverride.swapRest,
        SlotOverride.swapRetinol,
        SlotOverride.swapAha,
        SlotOverride.swapMask,
        SlotOverride.skipActive,
      ]) {
        expect(
          RoutineNotificationActions.decideSlotSchedule(
            slotEnabled: true,
            isPaused: false,
            isTodayWeekday: true,
            timeHasPassedToday: true,
            todayOverride: override,
            weeklyMessage: plannedMsg,
            effectiveTodayMessage: swappedMsg,
          ),
          const SlotReminderDecision(
            weeklyAction: WeeklyAlarmAction.normal,
            oneShotMessage: null,
          ),
        );
      }
    });

    test('edge cases: identical text uses normal weekly; empty effective delays weekly without one-shot; done today suppresses one-shot; empty weekly with non-empty swap emits only one-shot', () {
      // Identical effective message -> normal weekly alarm suffices.
      expect(
        RoutineNotificationActions.decideSlotSchedule(
          slotEnabled: true,
          isPaused: false,
          isTodayWeekday: true,
          timeHasPassedToday: false,
          todayOverride: SlotOverride.swapAha,
          weeklyMessage: plannedMsg,
          effectiveTodayMessage: plannedMsg,
        ),
        const SlotReminderDecision(
          weeklyAction: WeeklyAlarmAction.normal,
          oneShotMessage: null,
        ),
      );

      // Active-only slot where skipActive leaves 0 steps -> delay weekly, no one-shot.
      expect(
        RoutineNotificationActions.decideSlotSchedule(
          slotEnabled: true,
          isPaused: false,
          isTodayWeekday: true,
          timeHasPassedToday: false,
          todayOverride: SlotOverride.skipActive,
          weeklyMessage: plannedMsg,
          effectiveTodayMessage: null,
        ),
        const SlotReminderDecision(
          weeklyAction: WeeklyAlarmAction.delayToNextWeek,
          oneShotMessage: null,
        ),
      );

      // Already completed today -> keep weekly delayed to next week, do not fire one-shot.
      expect(
        RoutineNotificationActions.decideSlotSchedule(
          slotEnabled: true,
          isPaused: false,
          isTodayWeekday: true,
          timeHasPassedToday: false,
          todayOverride: SlotOverride.swapRetinol,
          weeklyMessage: plannedMsg,
          effectiveTodayMessage: swappedMsg,
          isSlotDoneToday: true,
        ),
        const SlotReminderDecision(
          weeklyAction: WeeklyAlarmAction.delayToNextWeek,
          oneShotMessage: null,
        ),
      );

      // Planned rest night had 0 steps, user swapped to Retinol -> no weekly alarm, one-shot fires today.
      expect(
        RoutineNotificationActions.decideSlotSchedule(
          slotEnabled: true,
          isPaused: false,
          isTodayWeekday: true,
          timeHasPassedToday: false,
          todayOverride: SlotOverride.swapRetinol,
          weeklyMessage: null,
          effectiveTodayMessage: swappedMsg,
        ),
        const SlotReminderDecision(
          weeklyAction: WeeklyAlarmAction.none,
          oneShotMessage: swappedMsg,
        ),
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

  group('RoutineNotificationActions.planWeekdaySlotSchedule (Irritation Mode)',
      () {
    List<SkinCareProduct> fullShelf() => [
          SkinCareProduct(
            id: 101,
            name: 'Gentle Cleanser',
            type: ProductType.cleanser,
            useTime: UseTime.both,
          ),
          SkinCareProduct(
            id: 102,
            name: 'Retinol Treatment',
            type: ProductType.treatment,
            useTime: UseTime.pm,
            actives: const {ActiveIngredient.retinol},
          ),
          SkinCareProduct(
            id: 103,
            name: 'AHA Toner',
            type: ProductType.toner,
            useTime: UseTime.pm,
            actives: const {ActiveIngredient.aha},
          ),
          SkinCareProduct(
            id: 104,
            name: 'Barrier Moisturizer',
            type: ProductType.moisturizer,
            useTime: UseTime.both,
          ),
          SkinCareProduct(
            id: 105,
            name: 'Daily Sunscreen',
            type: ProductType.sunscreen,
            useTime: UseTime.am,
          ),
        ];

    test(
        'decision table covers outside mode, strong night in mode, rest night in mode, restart week, ended, ended early, paused, and disabled slot',
        () {
      // Thu Dec 3 09:00; plan: 3 Retinol, 2 AHA
      // Mon=Ret, Tue=AHA, Wed=Ret, Thu=Rest, Fri=AHA, Sat=Ret, Sun=Rest
      final now = DateTime(2026, 12, 3, 9, 0);
      final plan = RoutineEngine.generate(
        fullShelf(),
        today: now,
        config: const RoutineConfig(
          retinolNightsPerWeek: 3,
          ahaNightsPerWeek: 2,
          maskNightsPerWeek: 0,
        ),
      );
      const nightTime = ReminderTime(hour: 21, minute: 30);

      // 1. Outside mode -> normal weekly, 0 mode one-shots.
      final outside = RoutineNotificationActions.planWeekdaySlotSchedule(
        weekday: DateTime.friday,
        slot: WidgetSlot.night,
        slotEnabled: true,
        time: nightTime,
        now: now,
        pausedUntil: null,
        plan: plan,
        irritationMode: null,
      );
      expect(outside.weeklyAction, WeeklyAlarmAction.normal);
      expect(outside.modeOneShots, isEmpty);

      // Active 7d mode (Dec 3..9) + 7d gentle restart (Dec 10..16).
      final mode = IrritationMode.start(
        today: now,
        severity: IrritationSeverity.moderate,
        days: 7,
        gentleRestart: true,
      );

      // 2. In mode WITH strong night + restart week kept (Fri = AHA #1 in restart):
      // Dec 4 (Fri) gets Recovery night one-shot; Dec 11 (Fri restart #1 AHA) is KEPT
      // so Dec 11 keeps weekly alarm and does NOT get a one-shot!
      final friInMode = RoutineNotificationActions.planWeekdaySlotSchedule(
        weekday: DateTime.friday,
        slot: WidgetSlot.night,
        slotEnabled: true,
        time: nightTime,
        now: now,
        pausedUntil: null,
        plan: plan,
        irritationMode: mode,
      );
      expect(friInMode.weeklyAction, WeeklyAlarmAction.delayToNextWeek);
      expect(friInMode.weeklyNotBeforeDate, DateTime(2026, 12, 5));
      expect(friInMode.modeOneShots.length, 1);
      expect(friInMode.modeOneShots.single.date, DateTime(2026, 12, 4));
      expect(friInMode.modeOneShots.single.id, 2147483200 + 1 * 2 + 1);
      expect(
        friInMode.modeOneShots.single.message.title,
        'Night routine: Recovery night',
      );
      expect(
        friInMode.modeOneShots.single.message.body,
        isNot(contains('AHA Toner')),
      );

      // Mon has strong night in active mode (Dec 7) AND capped strong night in restart (Dec 14):
      final monInMode = RoutineNotificationActions.planWeekdaySlotSchedule(
        weekday: DateTime.monday,
        slot: WidgetSlot.night,
        slotEnabled: true,
        time: nightTime,
        now: now,
        pausedUntil: null,
        plan: plan,
        irritationMode: mode,
      );
      expect(monInMode.weeklyAction, WeeklyAlarmAction.delayToNextWeek);
      expect(monInMode.weeklyNotBeforeDate, DateTime(2026, 12, 15));
      expect(monInMode.modeOneShots.length, 2);
      expect(monInMode.modeOneShots[0].date, DateTime(2026, 12, 7));
      expect(monInMode.modeOneShots[0].message.title, 'Night routine: Recovery night');
      expect(monInMode.modeOneShots[1].date, DateTime(2026, 12, 14));
      expect(monInMode.modeOneShots[1].message.title, 'Night routine: Rest night');

      // 3. In mode WITHOUT strong night (Thu = Rest night): normal weekly, 0 mode one-shots.
      final thuRestInMode = RoutineNotificationActions.planWeekdaySlotSchedule(
        weekday: DateTime.thursday,
        slot: WidgetSlot.night,
        slotEnabled: true,
        time: nightTime,
        now: now,
        pausedUntil: null,
        plan: plan,
        irritationMode: mode,
      );
      expect(thuRestInMode.weeklyAction, WeeklyAlarmAction.normal);
      expect(thuRestInMode.modeOneShots, isEmpty);

      // 4. Ended mode (Dec 17) -> normal weekly, 0 mode one-shots.
      final afterEnded = RoutineNotificationActions.planWeekdaySlotSchedule(
        weekday: DateTime.monday,
        slot: WidgetSlot.night,
        slotEnabled: true,
        time: nightTime,
        now: DateTime(2026, 12, 17, 9, 0),
        pausedUntil: null,
        plan: plan,
        irritationMode: mode,
      );
      expect(afterEnded.weeklyAction, WeeklyAlarmAction.normal);
      expect(afterEnded.modeOneShots, isEmpty);

      // 5. Ended early -> normal weekly, 0 mode one-shots.
      final endedEarly = RoutineNotificationActions.planWeekdaySlotSchedule(
        weekday: DateTime.monday,
        slot: WidgetSlot.night,
        slotEnabled: true,
        time: nightTime,
        now: now,
        pausedUntil: null,
        plan: plan,
        irritationMode: mode.copyWith(endedEarly: true),
      );
      expect(endedEarly.weeklyAction, WeeklyAlarmAction.normal);
      expect(endedEarly.modeOneShots, isEmpty);

      // 6. Paused across Dec 3..5 -> Dec 4 Fri one-shot is suppressed, weekly pausedUntil kept.
      final pausedFri = RoutineNotificationActions.planWeekdaySlotSchedule(
        weekday: DateTime.friday,
        slot: WidgetSlot.night,
        slotEnabled: true,
        time: nightTime,
        now: now,
        pausedUntil: DateTime(2026, 12, 6),
        plan: plan,
        irritationMode: mode,
      );
      expect(pausedFri.modeOneShots, isEmpty);
      expect(pausedFri.weeklyNotBeforeDate, DateTime(2026, 12, 6));

      // 7. Slot disabled -> WeeklyAlarmAction.none, 0 mode one-shots.
      final disabledMon = RoutineNotificationActions.planWeekdaySlotSchedule(
        weekday: DateTime.monday,
        slot: WidgetSlot.night,
        slotEnabled: false,
        time: nightTime,
        now: now,
        pausedUntil: null,
        plan: plan,
        irritationMode: mode,
      );
      expect(disabledMon.weeklyAction, WeeklyAlarmAction.none);
      expect(disabledMon.modeOneShots, isEmpty);
    });

    test(
        'pending alarm count never exceeds documented bounds and reserved IDs never collide',
        () {
      final shelf = fullShelf();
      final maxConfig = const RoutineConfig(
        retinolNightsPerWeek: 3,
        ahaNightsPerWeek: 3,
        maskNightsPerWeek: 0,
      );
      final settings = const ReminderSettings(
        morningEnabled: true,
        nightEnabled: true,
      );

      final usedProductIds = shelf.map((p) => p.id).toSet();
      final weeklyIds = ReminderMessageBuilder.allReminderIds().toSet();
      final snoozeIds = RoutineNotificationActions.allSnoozeIds().toSet();
      final overrideIds =
          RoutineNotificationActions.allOverrideOneShotIds().toSet();
      final irritationIds =
          RoutineNotificationActions.allIrritationOneShotIds().toSet();

      // All ID blocks are pairwise disjoint.
      expect(usedProductIds.intersection(weeklyIds), isEmpty);
      expect(weeklyIds.intersection(snoozeIds), isEmpty);
      expect(weeklyIds.intersection(overrideIds), isEmpty);
      expect(weeklyIds.intersection(irritationIds), isEmpty);
      expect(snoozeIds.intersection(overrideIds), isEmpty);
      expect(snoozeIds.intersection(irritationIds), isEmpty);
      expect(overrideIds.intersection(irritationIds), isEmpty);

      // Test every weekday start with max 14d UI mode and max 30d backup mode.
      for (var dayOffset = 0; dayOffset < 7; dayOffset++) {
        final now = DateTime(2026, 12, 1 + dayOffset, 6, 0);
        final plan = RoutineEngine.generate(shelf, today: now, config: maxConfig);

        final uiMode = IrritationMode.start(
          today: now,
          severity: IrritationSeverity.strong,
          days: 14,
          gentleRestart: true,
        );
        final uiSchedule = RoutineNotificationActions.planFullSchedule(
          settings: settings,
          plan: plan,
          now: now,
          irritationMode: uiMode,
        );
        final uiModeOneShots = uiSchedule.expand((s) => s.modeOneShots).toList();
        final uiWeeklyCount = uiSchedule
            .where((s) => s.weeklyAction != WeeklyAlarmAction.none)
            .length;
        // Max UI alarms: 14 weekly + mode one-shots + 2 snoozes + 2 overrides <= 34.
        expect(
          uiWeeklyCount + uiModeOneShots.length + 4,
          lessThanOrEqualTo(RoutineNotificationActions.maxPendingAlarmsUiBound),
        );
        expect(
          uiModeOneShots.map((m) => m.id).toSet().length,
          uiModeOneShots.length,
        );

        final maxBackupMode = IrritationMode.start(
          today: now,
          severity: IrritationSeverity.strong,
          days: 30,
          gentleRestart: true,
        );
        final backupSchedule = RoutineNotificationActions.planFullSchedule(
          settings: settings,
          plan: plan,
          now: now,
          irritationMode: maxBackupMode,
        );
        final backupModeOneShots =
            backupSchedule.expand((s) => s.modeOneShots).toList();
        final backupWeeklyCount = backupSchedule
            .where((s) => s.weeklyAction != WeeklyAlarmAction.none)
            .length;
        expect(
          backupWeeklyCount + backupModeOneShots.length + 4,
          lessThanOrEqualTo(RoutineNotificationActions.maxPendingAlarmsBound),
        );
      }
    });
  });
}
