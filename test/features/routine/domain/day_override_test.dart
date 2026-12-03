import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/history_calendar.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/data/routine_reminder_service.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_engine.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class _InMemoryStore implements KeyValueStore {
  final Map<String, dynamic> data = {};

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys.toList();

  @override
  Future<void> putRaw(String key, dynamic value) async {
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    data.remove(key);
  }
}

class _ScheduledAlarmCall {
  final int id;
  final String title;
  final String body;
  final String? payload;
  final tz.TZDateTime scheduledDate;
  final bool repeatWeekly;
  final bool delayFirstFire;

  const _ScheduledAlarmCall({
    required this.id,
    required this.title,
    required this.body,
    required this.payload,
    required this.scheduledDate,
    required this.repeatWeekly,
    required this.delayFirstFire,
  });
}

class _RecordingNotificationService extends LocalNotificationService {
  final List<int> canceledIds = [];
  final List<_ScheduledAlarmCall> scheduledAlarms = [];

  @override
  Future<void> cancelNotificationById(int id) async {
    canceledIds.add(id);
  }

  @override
  Future<bool> canScheduleExactAlarms() async => true;

  @override
  Future<void> scheduleWeeklyRoutineReminder({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required AndroidScheduleMode scheduleMode,
    String? payload,
    bool repeatWeekly = true,
    bool delayFirstFire = false,
  }) async {
    scheduledAlarms.add(
      _ScheduledAlarmCall(
        id: id,
        title: title,
        body: body,
        payload: payload,
        scheduledDate: scheduledDate,
        repeatWeekly: repeatWeekly,
        delayFirstFire: delayFirstFire,
      ),
    );
  }
}

List<SkinCareProduct> _fullShelf() => [
      SkinCareProduct(
        id: 1,
        name: 'Gentle Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.both,
      ),
      SkinCareProduct(
        id: 2,
        name: 'Hydrating Toner',
        type: ProductType.toner,
        useTime: UseTime.both,
      ),
      SkinCareProduct(
        id: 3,
        name: 'Niacinamide Serum',
        type: ProductType.serum,
        useTime: UseTime.both,
        actives: const {ActiveIngredient.niacinamide},
      ),
      SkinCareProduct(
        id: 4,
        name: 'Retinol Treatment',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: const {ActiveIngredient.retinol},
      ),
      SkinCareProduct(
        id: 5,
        name: 'AHA Toner',
        type: ProductType.toner,
        useTime: UseTime.pm,
        actives: const {ActiveIngredient.aha},
      ),
      SkinCareProduct(
        id: 6,
        name: 'Soothing Mask',
        type: ProductType.mask,
        useTime: UseTime.pm,
      ),
      SkinCareProduct(
        id: 7,
        name: 'Barrier Moisturizer',
        type: ProductType.moisturizer,
        useTime: UseTime.both,
      ),
      SkinCareProduct(
        id: 8,
        name: 'Daily Sunscreen',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
      ),
    ];

void main() {
  setUpAll(() {
    tz_data.initializeTimeZones();
  });

  group('DayOverrideResolver core overrides', () {
    final wednesday = DateTime(2026, 12, 2); // Wednesday = AHA night by default

    test('skip active removes strong actives and masks, keeping gentle steps',
        () {
      final shelf = _fullShelf();
      final plan = RoutineEngine.generate(shelf, today: wednesday);

      // Monday is Retinol night; Wednesday is AHA night; Tuesday is Mask night.
      for (final weekday in [DateTime.monday, DateTime.tuesday, DateTime.wednesday]) {
        final planned = plan.days[weekday]!;
        expect(
          DayOverrideResolver.hasRemovableActiveOrMask(planned.pm),
          isTrue,
        );

        final effective = DayOverrideResolver.apply(
          planned: planned,
          products: shelf,
          date: wednesday,
          override: const DaySlotOverrides(night: SlotOverride.skipActive),
        );

        expect(effective.pmLabel, 'Rest night');
        expect(
          effective.pm.map((s) => s.product.id),
          [1, 2, 3, 7],
        );
        expect(
          DayOverrideResolver.hasRemovableActiveOrMask(effective.pm),
          isFalse,
        );
      }

      // Morning with only gentle steps has no removable active.
      final wedPlanned = plan.days[DateTime.wednesday]!;
      expect(
        DayOverrideResolver.hasRemovableActiveOrMask(wedPlanned.am),
        isFalse,
      );

      // Morning with a mask (or strong active) strips only that step.
      final amWithMask = DayRoutine(
        am: [
          ...wedPlanned.am,
          RoutineStep(product: shelf[5], type: ProductType.mask),
        ],
        pm: wedPlanned.pm,
        pmLabel: wedPlanned.pmLabel,
      );
      expect(
        DayOverrideResolver.hasRemovableActiveOrMask(amWithMask.am),
        isTrue,
      );
      final skippedAmActive = DayOverrideResolver.apply(
        planned: amWithMask,
        products: shelf,
        date: wednesday,
        override: const DaySlotOverrides(morning: SlotOverride.skipActive),
      );
      expect(
        skippedAmActive.am.map((s) => s.product.id),
        wedPlanned.am.map((s) => s.product.id),
      );
    });

    test('skip whole slot empties only that slot and leaves the other intact',
        () {
      final shelf = _fullShelf();
      final plan = RoutineEngine.generate(shelf, today: wednesday);
      final planned = plan.days[DateTime.wednesday]!;

      final skipPm = DayOverrideResolver.apply(
        planned: planned,
        products: shelf,
        date: wednesday,
        override: const DaySlotOverrides(night: SlotOverride.skipSlot),
      );
      expect(skipPm.am.map((s) => s.product.id), planned.am.map((s) => s.product.id));
      expect(skipPm.pm, isEmpty);
      expect(skipPm.pmLabel, 'Skipped');

      final skipAm = DayOverrideResolver.apply(
        planned: planned,
        products: shelf,
        date: wednesday,
        override: const DaySlotOverrides(morning: SlotOverride.skipSlot),
      );
      expect(skipAm.am, isEmpty);
      expect(skipAm.pm.map((s) => s.product.id), planned.pm.map((s) => s.product.id));
      expect(skipAm.pmLabel, planned.pmLabel);
    });

    test('swap tonight builds Rest, Retinol, AHA, and Mask nights in layering order',
        () {
      final shelf = _fullShelf();
      final plan = RoutineEngine.generate(shelf, today: wednesday);
      final planned = plan.days[DateTime.wednesday]!;

      final rest = DayOverrideResolver.apply(
        planned: planned,
        products: shelf,
        date: wednesday,
        override: const DaySlotOverrides(night: SlotOverride.swapRest),
      );
      expect(rest.pmLabel, 'Rest night');
      expect(rest.pm.map((s) => s.product.id), [1, 2, 3, 7]);

      final retinol = DayOverrideResolver.apply(
        planned: planned,
        products: shelf,
        date: wednesday,
        override: const DaySlotOverrides(night: SlotOverride.swapRetinol),
      );
      expect(retinol.pmLabel, 'Retinol night');
      expect(retinol.pm.map((s) => s.product.id), [1, 2, 3, 4, 7]);

      final aha = DayOverrideResolver.apply(
        planned: planned,
        products: shelf,
        date: wednesday,
        override: const DaySlotOverrides(night: SlotOverride.swapAha),
      );
      expect(aha.pmLabel, 'AHA night');
      // Strong active (AHA id 5) sits after gentle toner/serum and before moisturizer.
      expect(aha.pm.map((s) => s.product.id), [1, 2, 3, 5, 7]);

      final mask = DayOverrideResolver.apply(
        planned: planned,
        products: shelf,
        date: wednesday,
        override: const DaySlotOverrides(night: SlotOverride.swapMask),
      );
      expect(mask.pmLabel, 'Mask night');
      // Mask follows cleanser and precedes toner/serum/moisturizer per RoutineEngine.
      expect(mask.pm.map((s) => s.product.id), [1, 6, 2, 3, 7]);

      // Weekly plan is untouched.
      expect(plan.days[DateTime.wednesday]!.pmLabel, 'AHA night');
      expect(plan.days[DateTime.monday]!.pmLabel, 'Retinol night');
    });

    test('unavailable or expired products are excluded from swaps and fall back safely',
        () {
      final shelfWithoutAhaExpiredRetinol = [
        SkinCareProduct(
          id: 1,
          name: 'Gentle Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
        ),
        SkinCareProduct(
          id: 4,
          name: 'Expired Retinol',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: const {ActiveIngredient.retinol},
          expiryDate: DateTime(2026, 12, 1), // expired before 2026-12-02
        ),
        SkinCareProduct(
          id: 7,
          name: 'Moisturizer',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
        ),
      ];

      final available = DayOverrideResolver.availableNightSwaps(
        products: shelfWithoutAhaExpiredRetinol,
        date: wednesday,
      );
      expect(available, [NightSwapType.rest]);

      final plan = RoutineEngine.generate(
        shelfWithoutAhaExpiredRetinol,
        today: wednesday,
      );
      final planned = plan.days[DateTime.wednesday]!;

      // Even if a stored swapRetinol or swapAha override exists, it falls back
      // to Rest night without scheduling expired or missing actives.
      for (final swap in [
        SlotOverride.swapRetinol,
        SlotOverride.swapAha,
        SlotOverride.swapMask,
      ]) {
        final effective = DayOverrideResolver.apply(
          planned: planned,
          products: shelfWithoutAhaExpiredRetinol,
          date: wednesday,
          override: DaySlotOverrides(night: swap),
        );
        expect(effective.pmLabel, 'Rest night');
        expect(effective.pm.map((s) => s.product.id), [1, 7]);
      }
    });

    test('retinol and AHA never share a night on any swap', () {
      final shelf = [
        ..._fullShelf(),
        SkinCareProduct(
          id: 9,
          name: 'Dual Active',
          type: ProductType.serum,
          useTime: UseTime.pm,
          actives: const {ActiveIngredient.retinol, ActiveIngredient.aha},
        ),
      ];
      final plan = RoutineEngine.generate(shelf, today: wednesday);
      final planned = plan.days[DateTime.wednesday]!;

      for (final swap in [
        SlotOverride.swapRest,
        SlotOverride.swapRetinol,
        SlotOverride.swapAha,
        SlotOverride.swapMask,
      ]) {
        final effective = DayOverrideResolver.apply(
          planned: planned,
          products: shelf,
          date: wednesday,
          override: DaySlotOverrides(night: swap),
        );
        final strongProducts = effective.pm.where(
          (s) =>
              s.product.actives.contains(ActiveIngredient.retinol) ||
              s.product.actives.contains(ActiveIngredient.aha),
        );
        // At most one strong active product is ever placed in a night.
        expect(strongProducts.length, lessThanOrEqualTo(1));
        if (swap == SlotOverride.swapAha) {
          expect(
            effective.pm.any(
              (s) => s.product.actives.contains(ActiveIngredient.retinol),
            ),
            isFalse,
          );
        }
      }
    });

    test('resolveForDate ignores overrides on other dates', () {
      final shelf = _fullShelf();
      final plan = RoutineEngine.generate(shelf, today: wednesday);
      final planned = plan.days[DateTime.wednesday]!;

      final effective = DayOverrideResolver.resolveForDate(
        planned: planned,
        products: shelf,
        date: wednesday,
        allOverrides: const {
          '2026-12-01': DaySlotOverrides(night: SlotOverride.skipSlot),
          '2026-12-03': DaySlotOverrides(night: SlotOverride.swapRest),
        },
      );
      expect(effective.pmLabel, planned.pmLabel);
      expect(effective.pm.map((s) => s.product.id), planned.pm.map((s) => s.product.id));
    });

    test('nightSwapWarnings keeps applicable PM warnings and excludes AM sunscreen warnings',
        () {
      final shelfWithoutSunscreen = _fullShelf()
          .where((p) => p.type != ProductType.sunscreen)
          .toList()
        ..add(
          SkinCareProduct(
            id: 99,
            name: 'Expired Serum',
            type: ProductType.serum,
            useTime: UseTime.pm,
            expiryDate: DateTime(2026, 11, 1),
          ),
        );
      final plan = RoutineEngine.generate(
        shelfWithoutSunscreen,
        today: wednesday,
      );
      expect(
        plan.warnings.any((w) => w.code == RoutineWarningCode.missingSunscreen),
        isTrue,
      );
      final swapWarnings = DayOverrideResolver.nightSwapWarnings(plan);
      expect(
        swapWarnings.any((w) => w.code == RoutineWarningCode.missingSunscreen),
        isFalse,
      );
      expect(
        swapWarnings.any((w) => w.code == RoutineWarningCode.expiredProduct),
        isTrue,
      );
    });
  });

  group('DayOverrideCodec pruning and validation', () {
    test('pruneOldEntries keeps 60-day boundary and drops 61+ days old entries',
        () {
      final today = DateTime(2026, 12, 2);
      final day60 = DateTime(2026, 12, 2 - 60); // 2026-10-03
      final day61 = DateTime(2026, 12, 2 - 61); // 2026-10-02
      final keyToday = StreakCalculator.dateKey(today);
      final key60 = StreakCalculator.dateKey(day60);
      final key61 = StreakCalculator.dateKey(day61);

      final pruned = DayOverrideCodec.pruneOldEntries(
        {
          keyToday: const DaySlotOverrides(night: SlotOverride.skipSlot),
          key60: const DaySlotOverrides(morning: SlotOverride.skipSlot),
          key61: const DaySlotOverrides(night: SlotOverride.swapRest),
        },
        today: today,
      );

      expect(pruned.keys.toSet(), {keyToday, key60});
      expect(pruned.containsKey(key61), isFalse);
    });

    test('tryFromJsonMap rejects swap on morning and invalid payloads', () {
      expect(
        DayOverrideCodec.tryFromJsonMap({
          '2026-12-02': {'morning': 'swap_rest'},
        }),
        isNull,
      );
      expect(
        DayOverrideCodec.tryFromJsonMap({
          '2026-12-02': {'evening': 'skip_slot'},
        }),
        isNull,
      );
      expect(
        DayOverrideCodec.tryFromJsonMap({
          '2026-02-30': {'night': 'skip_slot'},
        }),
        isNull,
      );
      expect(
        DayOverrideCodec.tryFromJsonMap({
          '2026-12-02': <String, dynamic>{},
        }),
        isNull,
      );
    });
  });

  group('Undo preserves checked steps, DailyLog, Streak, and History', () {
    final wednesday = DateTime(2026, 12, 2);

    test('skip then undo preserves already-checked steps; swap then undo prunes swapped-only step',
        () async {
      final shelf = _fullShelf();
      final plan = RoutineEngine.generate(shelf, today: wednesday);
      final planned = plan.days[DateTime.wednesday]!; // AHA night: [1, 2, 5, 3, 7]

      final store = _InMemoryStore();
      final logs = DailyLogNotifier(SessionManager(store: store));
      final dateKey = StreakCalculator.dateKey(wednesday);

      // Check cleanser (1) and moisturizer (7) before overriding.
      await logs.toggleStep(
        date: wednesday,
        isMorning: false,
        productId: 1,
        dayRoutine: planned,
      );
      await logs.toggleStep(
        date: wednesday,
        isMorning: false,
        productId: 7,
        dayRoutine: planned,
      );
      expect(logs.state[dateKey]!.pmCheckedIds, {1, 7});

      // Swap to Retinol night and check Retinol (4) as well.
      final swapped = DayOverrideResolver.apply(
        planned: planned,
        products: shelf,
        date: wednesday,
        override: const DaySlotOverrides(night: SlotOverride.swapRetinol),
      );
      await logs.recomputeDoneForDate(
        date: wednesday,
        effectiveRoutine: swapped,
      );
      await logs.toggleStep(
        date: wednesday,
        isMorning: false,
        productId: 4,
        dayRoutine: swapped,
      );
      expect(logs.state[dateKey]!.pmCheckedIds, {1, 4, 7});

      // Undo back to planned AHA night: cleanser (1) & moisturizer (7) stay
      // checked, while retinol (4) — not in planned AHA night — is pruned.
      await logs.recomputeDoneForDate(
        date: wednesday,
        effectiveRoutine: planned,
        pruneToEffective: true,
      );
      expect(logs.state[dateKey]!.pmCheckedIds, {1, 7});
      expect(logs.state[dateKey]!.done, isFalse);

      // Skipping the whole slot keeps checked IDs intact until undo.
      final skipped = DayOverrideResolver.apply(
        planned: planned,
        products: shelf,
        date: wednesday,
        override: const DaySlotOverrides(night: SlotOverride.skipSlot),
      );
      await logs.recomputeDoneForDate(
        date: wednesday,
        effectiveRoutine: skipped,
      );
      expect(logs.state[dateKey]!.pmCheckedIds, {1, 7});

      // Undo skip restores checked IDs (1 and 7 still checked).
      await logs.recomputeDoneForDate(
        date: wednesday,
        effectiveRoutine: planned,
        pruneToEffective: true,
      );
      expect(logs.state[dateKey]!.pmCheckedIds, {1, 7});
    });

    test('both slots skipped is neutral for streak; one slot skipped + other done counts as done',
        () {
      // Both slots skipped -> empty effective steps -> computeDone is false.
      expect(
        DailyLogRecord.computeDone(
          amCheckedIds: const {},
          pmCheckedIds: const {},
          amPlanIds: const {},
          pmPlanIds: const {},
        ),
        isFalse,
      );

      // Night skipped, Morning done -> day is done!
      expect(
        DailyLogRecord.computeDone(
          amCheckedIds: const {1, 2, 3, 7, 8},
          pmCheckedIds: const {},
          amPlanIds: const {1, 2, 3, 7, 8},
          pmPlanIds: const {},
        ),
        isTrue,
      );

      // Streak across a fully skipped day (Dec 1) stays unbroken without
      // extending the count.
      final overrides = const {
        '2026-12-01': DaySlotOverrides(
          morning: SlotOverride.skipSlot,
          night: SlotOverride.skipSlot,
        ),
      };
      final excused = DayOverrideCodec.fullySkippedDates(overrides);

      final doneDatesWithSkippedMiddle = {'2026-11-30', '2026-12-02'};
      expect(
        StreakCalculator.current(
          doneDatesWithSkippedMiddle,
          DateTime(2026, 12, 2),
          skippedDates: excused,
        ),
        2,
      );
      expect(
        StreakCalculator.longestStreak(
          doneDatesWithSkippedMiddle,
          DateTime(2026, 12, 2),
          skippedDates: excused,
        ),
        2,
      );

      // Skipped alone on today does NOT extend the streak.
      final twoDaysSkipped = DayOverrideCodec.fullySkippedDates(const {
        '2026-12-01': DaySlotOverrides(
          morning: SlotOverride.skipSlot,
          night: SlotOverride.skipSlot,
        ),
        '2026-12-02': DaySlotOverrides(
          morning: SlotOverride.skipSlot,
          night: SlotOverride.skipSlot,
        ),
      });
      expect(
        StreakCalculator.current(
          const {'2026-11-30'},
          DateTime(2026, 12, 2),
          skippedDates: twoDaysSkipped,
        ),
        1,
      );
    });

    test('HistoryCalendarBuilder marks fully skipped day as Paused/isSkippedByUser and half-skipped normally',
        () {
      final skippedDates = DayOverrideCodec.fullySkippedDates(const {
        '2026-12-02': DaySlotOverrides(
          morning: SlotOverride.skipSlot,
          night: SlotOverride.skipSlot,
        ),
      });

      // Even with zero logs and zero pausedDates, a fully skipped day shows history.
      expect(
        HistoryCalendarBuilder.hasAnyHistory(
          const {},
          DateTime(2026, 12, 3),
          skippedDates: skippedDates,
        ),
        isTrue,
      );

      final grid = HistoryCalendarBuilder.buildMonth(
        year: 2026,
        month: 12,
        logs: const {
          // Half-skipped Dec 1 where Morning was partially checked -> Partial.
          '2026-12-01': DailyLogRecord(
            amCheckedIds: {1},
            pmCheckedIds: {},
            done: false,
          ),
          // Half-skipped Dec 3 where Morning was completed -> Done.
          '2026-12-03': DailyLogRecord(
            amCheckedIds: {1, 8},
            pmCheckedIds: {},
            done: true,
          ),
        },
        pausedDates: const {},
        skippedDates: skippedDates,
        today: DateTime(2026, 12, 3),
      );

      final dec1 = grid.days.singleWhere((c) => c.dateKey == '2026-12-01');
      final dec2 = grid.days.singleWhere((c) => c.dateKey == '2026-12-02');
      final dec3 = grid.days.singleWhere((c) => c.dateKey == '2026-12-03');

      expect(dec1.status, HistoryDayStatus.partial);
      expect(dec1.isSkippedByUser, isFalse);

      expect(dec2.status, HistoryDayStatus.paused);
      expect(dec2.isSkippedByUser, isTrue);
      expect(dec2.isPaused, isFalse);

      expect(dec3.status, HistoryDayStatus.done);
      expect(dec3.isSkippedByUser, isFalse);
    });
  });

  group('RoutineReminderService single-day overrides', () {
    test('skip before fire time delays only that alarm to next week, cancels snooze, and undo restores today',
        () async {
      final utc = tz.getLocation('UTC');
      // Wednesday 2026-12-02 at 18:00, Night reminder at 21:30.
      final now = tz.TZDateTime(utc, 2026, 12, 2, 18, 0);
      final shelf = _fullShelf();
      final plan = RoutineEngine.generate(shelf, today: now);
      const settings = ReminderSettings(
        morningEnabled: true,
        morningTime: ReminderTime(hour: 7, minute: 30),
        nightEnabled: true,
        nightTime: ReminderTime(hour: 21, minute: 30),
      );

      final fakeNotifications = _RecordingNotificationService();
      final service = RoutineReminderService(
        fakeNotifications,
        nowProvider: () => now,
      );

      const skipNight = DaySlotOverrides(night: SlotOverride.skipSlot);
      final effective = DayOverrideResolver.apply(
        planned: plan.days[DateTime.wednesday]!,
        products: shelf,
        date: now,
        override: skipNight,
      );

      await service.reschedule(
        settings: settings,
        plan: plan,
        todayOverride: skipNight,
        todayEffectiveRoutine: effective,
      );

      // Still schedules all 14 weekly IDs without adding extra IDs.
      expect(fakeNotifications.scheduledAlarms.length, 14);
      expect(
        fakeNotifications.scheduledAlarms.map((a) => a.id).toSet(),
        ReminderMessageBuilder.allReminderIds().toSet(),
      );
      // Pending night snooze cancelled.
      expect(
        fakeNotifications.canceledIds,
        contains(
          RoutineNotificationActions.snoozeNotificationId(WidgetSlot.night),
        ),
      );

      final wedNightId = ReminderMessageBuilder.notificationId(
        weekday: DateTime.wednesday,
        slot: ReminderMessageBuilder.nightSlot,
      );
      final wedNightAlarm = fakeNotifications.scheduledAlarms
          .singleWhere((a) => a.id == wedNightId);
      expect(wedNightAlarm.scheduledDate, tz.TZDateTime(utc, 2026, 12, 9, 21, 30));
      expect(wedNightAlarm.repeatWeekly, isTrue);
      expect(wedNightAlarm.delayFirstFire, isTrue);
      expect(wedNightAlarm.title, contains('AHA night'));

      // Undo before 21:30 restores today's Wednesday 21:30 alarm.
      fakeNotifications.scheduledAlarms.clear();
      await service.reschedule(
        settings: settings,
        plan: plan,
        todayOverride: null,
        todayEffectiveRoutine: plan.days[DateTime.wednesday]!,
      );
      expect(fakeNotifications.scheduledAlarms.length, 14);
      final restoredAlarm = fakeNotifications.scheduledAlarms
          .singleWhere((a) => a.id == wedNightId);
      expect(restoredAlarm.scheduledDate, tz.TZDateTime(utc, 2026, 12, 2, 21, 30));
      expect(restoredAlarm.delayFirstFire, isFalse);
      expect(restoredAlarm.repeatWeekly, isTrue);
    });

    test(
        'swap and skip_active before fire time keep weekly alarm planned on next week and schedule one-shot today; undo/skip/time-passed/pause/midnight cancel one-shot',
        () async {
      final utc = tz.getLocation('UTC');
      final shelf = _fullShelf();
      final plan = RoutineEngine.generate(shelf, today: DateTime(2026, 12, 2));
      const settings = ReminderSettings(
        morningEnabled: false,
        nightEnabled: true,
        nightTime: ReminderTime(hour: 21, minute: 30),
      );

      const swapRetinol = DaySlotOverrides(night: SlotOverride.swapRetinol);
      final swappedEffective = DayOverrideResolver.apply(
        planned: plan.days[DateTime.wednesday]!,
        products: shelf,
        date: DateTime(2026, 12, 2),
        override: swapRetinol,
      );

      final wedNightId = ReminderMessageBuilder.notificationId(
        weekday: DateTime.wednesday,
        slot: ReminderMessageBuilder.nightSlot,
      );
      final nightOneShotId =
          RoutineNotificationActions.overrideOneShotNotificationId(
        WidgetSlot.night,
      );

      // 1. Swap before 21:30 -> weekly alarm moves to next week with PLANNED
      //    AHA text, and one-shot 2147483103 fires today with SWAPPED Retinol text.
      final beforeNotifications = _RecordingNotificationService();
      final beforeService = RoutineReminderService(
        beforeNotifications,
        nowProvider: () => tz.TZDateTime(utc, 2026, 12, 2, 19, 0),
      );
      await beforeService.reschedule(
        settings: settings,
        plan: plan,
        todayOverride: swapRetinol,
        todayEffectiveRoutine: swappedEffective,
      );
      expect(beforeNotifications.scheduledAlarms.length, 8); // 7 weekly + 1 one-shot
      final weeklyWed = beforeNotifications.scheduledAlarms
          .singleWhere((a) => a.id == wedNightId);
      expect(weeklyWed.scheduledDate, tz.TZDateTime(utc, 2026, 12, 9, 21, 30));
      expect(weeklyWed.repeatWeekly, isTrue);
      expect(weeklyWed.delayFirstFire, isTrue);
      expect(weeklyWed.title, 'Night routine: AHA night');
      expect(weeklyWed.body, contains('AHA Toner'));

      final oneShotWed = beforeNotifications.scheduledAlarms
          .singleWhere((a) => a.id == nightOneShotId);
      expect(oneShotWed.scheduledDate, tz.TZDateTime(utc, 2026, 12, 2, 21, 30));
      expect(oneShotWed.repeatWeekly, isFalse);
      expect(oneShotWed.delayFirstFire, isFalse);
      expect(oneShotWed.payload, RoutineNotificationActions.payloadRoutineNight);
      expect(oneShotWed.title, 'Night routine: Retinol night');
      expect(oneShotWed.body, contains('Retinol Treatment'));

      // 2. Skip active before 21:30 -> same one-shot protection (weekly stays AHA).
      const skipActive = DaySlotOverrides(night: SlotOverride.skipActive);
      final skipActiveEffective = DayOverrideResolver.apply(
        planned: plan.days[DateTime.wednesday]!,
        products: shelf,
        date: DateTime(2026, 12, 2),
        override: skipActive,
      );
      beforeNotifications.scheduledAlarms.clear();
      beforeNotifications.canceledIds.clear();
      await beforeService.reschedule(
        settings: settings,
        plan: plan,
        todayOverride: skipActive,
        todayEffectiveRoutine: skipActiveEffective,
      );
      expect(beforeNotifications.canceledIds, contains(nightOneShotId));
      final weeklyAfterSkipActive = beforeNotifications.scheduledAlarms
          .singleWhere((a) => a.id == wedNightId);
      expect(
        weeklyAfterSkipActive.scheduledDate,
        tz.TZDateTime(utc, 2026, 12, 9, 21, 30),
      );
      expect(weeklyAfterSkipActive.title, 'Night routine: AHA night');
      final skipActiveOneShot = beforeNotifications.scheduledAlarms
          .singleWhere((a) => a.id == nightOneShotId);
      expect(skipActiveOneShot.title, 'Night routine: Rest night');
      expect(skipActiveOneShot.body, isNot(contains('AHA Toner')));
      expect(skipActiveOneShot.repeatWeekly, isFalse);

      // 3. Undo before 21:30 -> cancels one-shot and restores today's weekly alarm.
      beforeNotifications.scheduledAlarms.clear();
      beforeNotifications.canceledIds.clear();
      await beforeService.reschedule(
        settings: settings,
        plan: plan,
        todayOverride: null,
        todayEffectiveRoutine: plan.days[DateTime.wednesday]!,
      );
      expect(beforeNotifications.canceledIds, contains(nightOneShotId));
      expect(beforeNotifications.scheduledAlarms.length, 7);
      expect(
        beforeNotifications.scheduledAlarms.any((a) => a.id == nightOneShotId),
        isFalse,
      );
      final restoredWed = beforeNotifications.scheduledAlarms
          .singleWhere((a) => a.id == wedNightId);
      expect(restoredWed.scheduledDate, tz.TZDateTime(utc, 2026, 12, 2, 21, 30));
      expect(restoredWed.delayFirstFire, isFalse);
      expect(restoredWed.title, 'Night routine: AHA night');

      // 4. Swap then skip before 21:30 -> cancels one-shot, weekly stays next week.
      beforeNotifications.scheduledAlarms.clear();
      beforeNotifications.canceledIds.clear();
      await beforeService.reschedule(
        settings: settings,
        plan: plan,
        todayOverride: const DaySlotOverrides(night: SlotOverride.skipSlot),
        todayEffectiveRoutine: DayOverrideResolver.apply(
          planned: plan.days[DateTime.wednesday]!,
          products: shelf,
          date: DateTime(2026, 12, 2),
          override: const DaySlotOverrides(night: SlotOverride.skipSlot),
        ),
      );
      expect(beforeNotifications.canceledIds, contains(nightOneShotId));
      expect(beforeNotifications.scheduledAlarms.length, 7);
      final skippedWed = beforeNotifications.scheduledAlarms
          .singleWhere((a) => a.id == wedNightId);
      expect(skippedWed.scheduledDate, tz.TZDateTime(utc, 2026, 12, 9, 21, 30));
      expect(skippedWed.delayFirstFire, isTrue);

      // 5. Paused -> cancels one-shot and schedules none.
      beforeNotifications.scheduledAlarms.clear();
      beforeNotifications.canceledIds.clear();
      await beforeService.reschedule(
        settings: settings.copyWith(pausedUntil: DateTime(2026, 12, 5)),
        plan: plan,
        todayOverride: swapRetinol,
        todayEffectiveRoutine: swappedEffective,
      );
      expect(beforeNotifications.canceledIds, contains(nightOneShotId));
      expect(
        beforeNotifications.scheduledAlarms.any((a) => a.id == nightOneShotId),
        isFalse,
      );

      // 6. After 21:30 -> next fire is next Wednesday (Dec 9), planned AHA text, no one-shot.
      final afterNotifications = _RecordingNotificationService();
      final afterService = RoutineReminderService(
        afterNotifications,
        nowProvider: () => tz.TZDateTime(utc, 2026, 12, 2, 22, 0),
      );
      await afterService.reschedule(
        settings: settings,
        plan: plan,
        todayOverride: swapRetinol,
        todayEffectiveRoutine: swappedEffective,
      );
      expect(afterNotifications.canceledIds, contains(nightOneShotId));
      expect(afterNotifications.scheduledAlarms.length, 7);
      final afterWed = afterNotifications.scheduledAlarms
          .singleWhere((a) => a.id == wedNightId);
      expect(afterWed.scheduledDate, tz.TZDateTime(utc, 2026, 12, 9, 21, 30));
      expect(afterWed.delayFirstFire, isFalse);
      expect(afterWed.title, 'Night routine: AHA night');
      expect(afterWed.body, contains('AHA Toner'));

      // 7. Cross-midnight (Thursday 00:01) -> cancels stale one-shots and schedules none.
      final nextDayNotifications = _RecordingNotificationService();
      final nextDayNow = tz.TZDateTime(utc, 2026, 12, 3, 0, 1);
      final nextDayService = RoutineReminderService(
        nextDayNotifications,
        nowProvider: () => nextDayNow,
      );
      await nextDayService.reschedule(
        settings: settings,
        plan: plan,
        todayOverride: null,
        todayEffectiveRoutine: plan.forDate(nextDayNow),
      );
      expect(nextDayNotifications.canceledIds, contains(nightOneShotId));
      expect(nextDayNotifications.scheduledAlarms.length, 7);
      expect(
        nextDayNotifications.scheduledAlarms.any((a) => a.id == nightOneShotId),
        isFalse,
      );
    });
  });

  group('WidgetSummaryBuilder skipped & swapped slots', () {
    test('builds skipped slot and swapped night snapshot and round-trips JSON',
        () {
      final wednesday = DateTime(2026, 12, 2);
      final shelf = _fullShelf();
      final plan = RoutineEngine.generate(shelf, today: wednesday);
      final planned = plan.days[DateTime.wednesday]!;

      const override = DaySlotOverrides(
        morning: SlotOverride.skipSlot,
        night: SlotOverride.swapRetinol,
      );
      final effective = DayOverrideResolver.apply(
        planned: planned,
        products: shelf,
        date: wednesday,
        override: override,
      );

      final snapshot = WidgetSummaryBuilder.buildDaySnapshot(
        plan: plan,
        logs: const {},
        now: DateTime(2026, 12, 2, 19, 0),
        effectiveDayRoutine: effective,
        morningSkipped: override.isMorningSkipped,
        nightSkipped: override.isNightSkipped,
      );

      expect(snapshot.am.isSkipped, isTrue);
      expect(snapshot.am.isDone, isFalse);
      expect(snapshot.am.isBlocked, isFalse);
      expect(snapshot.am.stepCount, 0);

      expect(snapshot.pm.isSkipped, isFalse);
      expect(snapshot.pm.nightLabel, 'Retinol night');
      expect(snapshot.pm.stepCount, 5);
      // Preview takes first 3 steps; ensure AHA Toner is absent and Retinol is in effective steps.
      expect(snapshot.pm.stepNames, isNot(contains('AHA Toner')));
      expect(
        effective.pm.map((s) => s.product.name),
        contains('Retinol Treatment'),
      );

      final roundTripped = WidgetDaySnapshot.fromJson(snapshot.toJson());
      expect(roundTripped.dateKey, snapshot.dateKey);
      expect(roundTripped.am.isSkipped, isTrue);
      expect(roundTripped.pm.nightLabel, 'Retinol night');
      expect(roundTripped.pm.stepCount, 5);
    });
  });

  group('RoutineReminderService Irritation Mode integration & idempotency', () {
    test(
        'schedules mode one-shots without mutating weekly text, cancels on endEarly, and is idempotent',
        () async {
      tz_data.initializeTimeZones();
      final utc = tz.UTC;
      // Wednesday 2026-12-02 08:00 (AHA night in default plan).
      final wedNow = tz.TZDateTime(utc, 2026, 12, 2, 8, 0);
      final shelf = _fullShelf();
      final plan = RoutineEngine.generate(shelf, today: wedNow);
      const settings = ReminderSettings(
        morningEnabled: false,
        nightEnabled: true,
        nightTime: ReminderTime(hour: 21, minute: 30),
      );
      final mode = IrritationMode.start(
        today: wedNow,
        severity: IrritationSeverity.mild,
        days: 3, // Wed Dec 2 .. Fri Dec 4; gentle restart Dec 5..11
        gentleRestart: true,
      );

      final notifications = _RecordingNotificationService();
      final service = RoutineReminderService(
        notifications,
        nowProvider: () => wedNow,
      );

      await service.reschedule(
        settings: settings,
        plan: plan,
        irritationMode: mode,
      );
      final firstPass = List.of(notifications.scheduledAlarms);

      // Reschedule twice -> identical scheduled alarms (idempotent).
      notifications.scheduledAlarms.clear();
      notifications.canceledIds.clear();
      await service.reschedule(
        settings: settings,
        plan: plan,
        irritationMode: mode,
      );
      expect(notifications.scheduledAlarms.length, firstPass.length);
      for (var i = 0; i < firstPass.length; i++) {
        expect(notifications.scheduledAlarms[i].id, firstPass[i].id);
        expect(notifications.scheduledAlarms[i].title, firstPass[i].title);
        expect(
          notifications.scheduledAlarms[i].scheduledDate,
          firstPass[i].scheduledDate,
        );
      }

      // Wed Dec 2 & Fri Dec 4 get Recovery night one-shots; Fri Dec 11 (2nd
      // Retinol night in restart week) gets Rest night one-shot.
      final oneShots = notifications.scheduledAlarms
          .where((a) => RoutineNotificationActions.isIrritationOneShotId(a.id))
          .toList()
        ..sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate));
      expect(oneShots.length, 3);
      expect(oneShots.every((a) => !a.repeatWeekly), isTrue);
      expect(
        oneShots.map((a) => a.title).toList(),
        [
          'Night routine: Recovery night',
          'Night routine: Recovery night',
          'Night routine: Rest night',
        ],
      );

      // Repeating Wednesday & Friday weekly alarms kept planned text and delayed past affected dates.
      final wedWeekly = notifications.scheduledAlarms.singleWhere(
        (a) =>
            a.id ==
            ReminderMessageBuilder.notificationId(
              weekday: DateTime.wednesday,
              slot: ReminderMessageBuilder.nightSlot,
            ),
      );
      expect(wedWeekly.repeatWeekly, isTrue);
      expect(wedWeekly.delayFirstFire, isTrue);
      expect(wedWeekly.title, 'Night routine: AHA night');
      expect(wedWeekly.scheduledDate, tz.TZDateTime(utc, 2026, 12, 9, 21, 30));

      // Ending early cancels all 74 reserved mode IDs and restores normal 7 Night alarms.
      notifications.scheduledAlarms.clear();
      notifications.canceledIds.clear();
      await service.reschedule(
        settings: settings,
        plan: plan,
        irritationMode: mode.copyWith(endedEarly: true),
      );
      expect(
        notifications.canceledIds,
        containsAll(RoutineNotificationActions.allIrritationOneShotIds()),
      );
      expect(notifications.scheduledAlarms.length, 7);
      expect(
        notifications.scheduledAlarms.any(
          (a) => RoutineNotificationActions.isIrritationOneShotId(a.id),
        ),
        isFalse,
      );
    });
  });
}
