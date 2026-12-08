import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

/// Action button tapped on a Morning or Night routine reminder notification.
enum RoutineNotificationAction {
  done,
  snooze,
}

/// Action to take for a single weekday's repeating weekly reminder alarm.
enum WeeklyAlarmAction {
  none,
  normal,
  delayToNextWeek,
}

/// Pure scheduling decision for one `(weekday, slot)` routine reminder.
///
/// The repeating weekly alarm ALWAYS uses the planned weekly message (never
/// swapped, active-skipped, or irritation-mode text). When a single-day override
/// changes today's message before today's reminder time, the weekly alarm is
/// delayed to next week and [oneShotMessage] is scheduled once for today.
class SlotReminderDecision {
  final WeeklyAlarmAction weeklyAction;
  final ReminderMessage? oneShotMessage;

  const SlotReminderDecision({
    required this.weeklyAction,
    this.oneShotMessage,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SlotReminderDecision &&
        other.weeklyAction == weeklyAction &&
        other.oneShotMessage == oneShotMessage;
  }

  @override
  int get hashCode => Object.hash(weeklyAction, oneShotMessage);

  @override
  String toString() =>
      'SlotReminderDecision(weeklyAction: $weeklyAction, oneShotMessage: $oneShotMessage)';
}

/// A single non-repeating irritation-mode or gentle-restart one-shot reminder
/// scheduled at the slot's normal clock time on [date].
class ModeOneShotPlan {
  final int id;
  final int dayIndex;
  final DateTime date;
  final ReminderMessage message;

  const ModeOneShotPlan({
    required this.id,
    required this.dayIndex,
    required this.date,
    required this.message,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ModeOneShotPlan &&
        other.id == id &&
        other.dayIndex == dayIndex &&
        other.date == date &&
        other.message == message;
  }

  @override
  int get hashCode => Object.hash(id, dayIndex, date, message);
}

/// Full pure-Dart schedule plan for one `(weekday, slot)` combining pause,
/// today-only override, and any active/gentle-restart [IrritationMode].
class WeekdaySlotSchedulePlan {
  final WeeklyAlarmAction weeklyAction;
  final DateTime? weeklyNotBeforeDate;
  final List<ModeOneShotPlan> modeOneShots;
  final ReminderMessage? todayOverrideOneShot;

  const WeekdaySlotSchedulePlan({
    required this.weeklyAction,
    this.weeklyNotBeforeDate,
    this.modeOneShots = const [],
    this.todayOverrideOneShot,
  });
}

/// Pure-Dart logic for routine reminder notification actions, payloads,
/// snooze IDs/fire times, and irritation-mode scheduling bounds.
class RoutineNotificationActions {
  const RoutineNotificationActions._();

  static const String doneActionId = 'routine_done';
  static const String snoozeActionId = 'routine_snooze';

  static const String doneActionLabel = 'Done';
  static const String snoozeActionLabel = 'Snooze 15 min';

  /// Base ID for one-shot snooze notifications (`2147483100` = Morning,
  /// `2147483101` = Night). Disjoint from product IDs (`1..2147482999`), the
  /// 14 weekly routine reminder IDs (`2147483002..2147483015`), override
  /// one-shot IDs (`2147483102..2147483103`), and irritation-mode one-shot IDs
  /// (`2147483200..2147483273`).
  static const int snoozeIdBase = 2147483100;

  /// Base ID for today-only override one-shot notifications (`2147483102` =
  /// Morning, `2147483103` = Night).
  static const int overrideOneShotIdBase = 2147483102;

  /// Base ID for 30-minute follow-up nudge one-shots (`2147483104` = Morning,
  /// `2147483105` = Night; `AMPM-045`).
  static const int followUpIdBase = 2147483104;
  static const Duration followUpDelay = Duration(minutes: 30);

  /// Notification ID for the optional midday sunscreen reapply reminder
  /// (`AMPM-047`).
  static const int sunscreenReapplyNotificationId = 2147483110;
  static const String sunscreenReapplyTitle = 'Sunscreen check-in';
  static const String sunscreenReapplyBody =
      'Time to reapply sunscreen if you are outdoors or near windows.';

  /// Notification ID for the optional evening "streak at risk" prompt
  /// (`AMPM-048`). Neutral wording; one tap opens Today.
  static const int streakReminderNotificationId = 2147483111;
  static const String streakReminderTitle = 'Routine check-in';
  static const String streakReminderBody =
      "Still time to log today's routine if you want to keep your streak going.";

  /// Base ID for irritation-mode / gentle-restart one-shot notifications:
  /// `2147483200 + dayIndex * 2 + slot` (`dayIndex` 0..36, covers up to 30-day
  /// backup mode + 7-day restart -> `2147483200..2147483273`).
  static const int irritationOneShotIdBase = 2147483200;
  static const int maxIrritationOneShotDays =
      IrritationMode.maxDurationDays + IrritationMode.gentleRestartDays;

  /// Worst-case pending alarms for UI-started modes (max 14d + 7d restart):
  /// 14 weekly + 2 snoozes + 2 today overrides + 16 strong-night mode
  /// one-shots = 34 alarms.
  static const int maxPendingAlarmsUiBound = 34;

  /// Worst-case pending alarms including 30-day backup-restored modes + 7-day
  /// restart: 14 weekly + 2 snoozes + 2 today overrides + 30 strong-night mode
  /// one-shots = 48 alarms.
  static const int maxPendingAlarmsBound = 48;

  static const Duration snoozeDuration = Duration(minutes: 15);

  static const String payloadRoutineMorning = 'routine:morning';
  static const String payloadRoutineNight = 'routine:night';

  /// Parses an Android notification action ID into a [RoutineNotificationAction].
  static RoutineNotificationAction? parseActionId(String? actionId) {
    if (actionId == doneActionId) return RoutineNotificationAction.done;
    if (actionId == snoozeActionId) return RoutineNotificationAction.snooze;
    return null;
  }

  /// Extracts the routine slot from a notification payload.
  static WidgetSlot? slotFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    if (payload == payloadRoutineMorning ||
        payload.startsWith('$payloadRoutineMorning:')) {
      return WidgetSlot.morning;
    }
    if (payload == payloadRoutineNight ||
        payload.startsWith('$payloadRoutineNight:')) {
      return WidgetSlot.night;
    }
    return null;
  }

  /// Canonical payload string for a routine reminder slot.
  static String payloadForSlot(WidgetSlot slot) {
    return slot == WidgetSlot.morning
        ? payloadRoutineMorning
        : payloadRoutineNight;
  }

  /// Fixed one-shot snooze notification ID for [slot] (`2147483100` morning,
  /// `2147483101` night).
  static int snoozeNotificationId(WidgetSlot slot) {
    final slotOffset = slot == WidgetSlot.morning
        ? ReminderMessageBuilder.morningSlot
        : ReminderMessageBuilder.nightSlot;
    return snoozeIdBase + slotOffset;
  }

  /// Both one-shot snooze notification IDs (`morning`, `night`).
  static List<int> allSnoozeIds() => [
        snoozeNotificationId(WidgetSlot.morning),
        snoozeNotificationId(WidgetSlot.night),
      ];

  /// Fixed one-shot override notification ID for [slot] (`2147483102` morning,
  /// `2147483103` night).
  static int overrideOneShotNotificationId(WidgetSlot slot) {
    final slotOffset = slot == WidgetSlot.morning
        ? ReminderMessageBuilder.morningSlot
        : ReminderMessageBuilder.nightSlot;
    return overrideOneShotIdBase + slotOffset;
  }

  /// Both one-shot override notification IDs (`morning`, `night`).
  static List<int> allOverrideOneShotIds() => [
        overrideOneShotNotificationId(WidgetSlot.morning),
        overrideOneShotNotificationId(WidgetSlot.night),
      ];

  /// Reserved one-shot notification ID for an irritation-mode / gentle-restart
  /// day (`dayIndex` 0..36 from today, `slot` Morning/Night).
  static int irritationOneShotNotificationId({
    required int dayIndex,
    required WidgetSlot slot,
  }) {
    if (dayIndex < 0 || dayIndex >= maxIrritationOneShotDays) {
      throw RangeError.range(
        dayIndex,
        0,
        maxIrritationOneShotDays - 1,
        'dayIndex',
      );
    }
    final slotOffset = slot == WidgetSlot.morning
        ? ReminderMessageBuilder.morningSlot
        : ReminderMessageBuilder.nightSlot;
    return irritationOneShotIdBase + dayIndex * 2 + slotOffset;
  }

  /// All 74 reserved irritation-mode one-shot notification IDs
  /// (`2147483200..2147483273`).
  static List<int> allIrritationOneShotIds() => [
        for (var i = 0; i < maxIrritationOneShotDays * 2; i++)
          irritationOneShotIdBase + i,
      ];

  static bool isIrritationOneShotId(int id) =>
      id >= irritationOneShotIdBase &&
      id < irritationOneShotIdBase + maxIrritationOneShotDays * 2;

  /// If [notificationId] belongs to the 14 weekly routine reminder IDs
  /// (`2147483002..2147483015`), returns its `(weekday, slot)`. Otherwise `null`.
  static ({int weekday, WidgetSlot slot})? parseWeeklyReminderId(
    int notificationId,
  ) {
    final offset = notificationId - ReminderMessageBuilder.idBase;
    if (offset < 2 || offset > 15) return null;
    final weekday = offset ~/ 2;
    final slot = offset.isEven ? WidgetSlot.morning : WidgetSlot.night;
    return (weekday: weekday, slot: slot);
  }

  /// Computes the one-shot snooze fire time (15 minutes after [now]).
  static DateTime snoozeFireTime(DateTime now) => now.add(snoozeDuration);

  /// Returns `true` when [slot] has planned steps for [dayRoutine] and every
  /// planned product ID is checked in [logs] for [date].
  static bool isSlotDone({
    required Map<String, DailyLogRecord> logs,
    required DateTime date,
    required WidgetSlot slot,
    required DayRoutine dayRoutine,
  }) {
    final steps = slot == WidgetSlot.morning ? dayRoutine.am : dayRoutine.pm;
    if (steps.isEmpty) return false;
    final record = logs[StreakCalculator.dateKey(date)];
    if (record == null) return false;
    final checkedIds =
        slot == WidgetSlot.morning ? record.amCheckedIds : record.pmCheckedIds;
    return steps.every((step) => checkedIds.contains(step.product.id));
  }

  /// Returns `true` iff a 15-minute snooze should be scheduled for [slot]:
  /// reminders are not paused now or at the snooze fire time, the slot has
  /// steps, and the slot is not already marked done for today.
  static bool shouldScheduleSnooze({
    required ReminderSettings settings,
    required Map<String, DailyLogRecord> logs,
    required DateTime now,
    required WidgetSlot slot,
    required DayRoutine dayRoutine,
  }) {
    final fireTime = snoozeFireTime(now);
    if (settings.isPausedOn(now) || settings.isPausedOn(fireTime)) {
      return false;
    }
    final steps = slot == WidgetSlot.morning ? dayRoutine.am : dayRoutine.pm;
    if (steps.isEmpty) return false;
    if (isSlotDone(
      logs: logs,
      date: now,
      slot: slot,
      dayRoutine: dayRoutine,
    )) {
      return false;
    }
    return true;
  }

  /// Pure decision for scheduling one `(weekday, slot)` routine reminder
  /// without Irritation Mode.
  static SlotReminderDecision decideSlotSchedule({
    required bool slotEnabled,
    required bool isPaused,
    required bool isTodayWeekday,
    required bool timeHasPassedToday,
    required SlotOverride? todayOverride,
    required ReminderMessage? weeklyMessage,
    required ReminderMessage? effectiveTodayMessage,
    bool isSlotDoneToday = false,
  }) {
    if (!slotEnabled) {
      return const SlotReminderDecision(weeklyAction: WeeklyAlarmAction.none);
    }

    final defaultWeekly = weeklyMessage == null
        ? WeeklyAlarmAction.none
        : WeeklyAlarmAction.normal;

    if (!isTodayWeekday ||
        isPaused ||
        timeHasPassedToday ||
        todayOverride == null) {
      return SlotReminderDecision(weeklyAction: defaultWeekly);
    }

    if (todayOverride == SlotOverride.skipSlot) {
      return SlotReminderDecision(
        weeklyAction: weeklyMessage == null
            ? WeeklyAlarmAction.none
            : WeeklyAlarmAction.delayToNextWeek,
      );
    }

    // swap_* or skipActive before today's reminder time.
    if (effectiveTodayMessage == null) {
      return SlotReminderDecision(
        weeklyAction: weeklyMessage == null
            ? WeeklyAlarmAction.none
            : WeeklyAlarmAction.delayToNextWeek,
      );
    }

    if (effectiveTodayMessage == weeklyMessage) {
      return SlotReminderDecision(weeklyAction: defaultWeekly);
    }

    return SlotReminderDecision(
      weeklyAction: weeklyMessage == null
          ? WeeklyAlarmAction.none
          : WeeklyAlarmAction.delayToNextWeek,
      oneShotMessage: isSlotDoneToday ? null : effectiveTodayMessage,
    );
  }

  /// Full pure-Dart scheduling plan for one `(weekday, slot)` combining
  /// reminder pause, today-only override (`2147483102..2147483103`), and any
  /// active/gentle-restart [IrritationMode] (`2147483200..2147483273`).
  ///
  /// Only occurrences covered by active mode or restart window whose planned
  /// slot contains a strong active and whose effective text differs from the
  /// repeating weekly plan emit a mode one-shot and push [weeklyNotBeforeDate]
  /// past that affected date.
  static WeekdaySlotSchedulePlan planWeekdaySlotSchedule({
    required int weekday,
    required WidgetSlot slot,
    required bool slotEnabled,
    required ReminderTime time,
    required DateTime now,
    required DateTime? pausedUntil,
    required RoutinePlan plan,
    required IrritationMode? irritationMode,
    SlotOverride? todaySlotOverride,
    DayRoutine? todayEffectiveRoutine,
    bool isSlotDoneToday = false,
  }) {
    if (!slotEnabled) {
      return const WeekdaySlotSchedulePlan(
        weeklyAction: WeeklyAlarmAction.none,
      );
    }

    final isMorning = slot == WidgetSlot.morning;
    final plannedDayRoutine = plan.days[weekday];
    final weeklyMessage = plannedDayRoutine == null
        ? null
        : ReminderMessageBuilder.build(
            dayRoutine: plannedDayRoutine,
            isMorning: isMorning,
          );

    final todayDate = DateTime(now.year, now.month, now.day);
    final nowClock = DateTime.utc(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
      now.second,
      now.millisecond,
      now.microsecond,
    );
    final isTodayWeekday = weekday == now.weekday;
    final todayFireClock = DateTime.utc(
      todayDate.year,
      todayDate.month,
      todayDate.day,
      time.hour,
      time.minute,
    );
    final timeHasPassedToday =
        isTodayWeekday && !todayFireClock.isAfter(nowClock);
    final pauseDate = pausedUntil == null
        ? null
        : DateTime(pausedUntil.year, pausedUntil.month, pausedUntil.day);
    final isPausedToday =
        pauseDate != null && todayDate.isBefore(pauseDate);

    final effectiveTodayMessage =
        isTodayWeekday && todayEffectiveRoutine != null
            ? ReminderMessageBuilder.build(
                dayRoutine: todayEffectiveRoutine,
                isMorning: isMorning,
              )
            : null;

    final todayDecision = decideSlotSchedule(
      slotEnabled: slotEnabled,
      isPaused: isPausedToday,
      isTodayWeekday: isTodayWeekday,
      timeHasPassedToday: timeHasPassedToday,
      todayOverride: todaySlotOverride,
      weeklyMessage: weeklyMessage,
      effectiveTodayMessage: effectiveTodayMessage,
      isSlotDoneToday: isSlotDoneToday,
    );

    final modeOneShots = <ModeOneShotPlan>[];
    DateTime? modeNotBeforeDate;

    if (irritationMode != null &&
        !irritationMode.isExpiredOn(todayDate) &&
        plannedDayRoutine != null) {
      final plannedSteps =
          isMorning ? plannedDayRoutine.am : plannedDayRoutine.pm;
      final hasStrongPlanned =
          plannedSteps.any(IrritationModeResolver.isStrongActiveStep);

      if (hasStrongPlanned) {
        final daysToEnd = _utcDaysBetween(
          todayDate,
          irritationMode.effectiveEndDate,
        );
        final lastDayIndex =
            daysToEnd.clamp(-1, maxIrritationOneShotDays - 1);

        for (var dayIndex = 0; dayIndex <= lastDayIndex; dayIndex++) {
          final candidateDate = DateTime(
            todayDate.year,
            todayDate.month,
            todayDate.day + dayIndex,
          );
          if (candidateDate.weekday != weekday) continue;

          final candidateFireClock = DateTime.utc(
            candidateDate.year,
            candidateDate.month,
            candidateDate.day,
            time.hour,
            time.minute,
          );
          if (!candidateFireClock.isAfter(nowClock)) continue;

          if (!irritationMode.isEffectiveOn(candidateDate)) continue;
          if (pauseDate != null && candidateDate.isBefore(pauseDate)) continue;

          final modeRoutine = IrritationModeResolver.applyToDay(
            planned: plannedDayRoutine,
            plan: plan,
            date: candidateDate,
            mode: irritationMode,
          );
          final modeMessage = ReminderMessageBuilder.build(
            dayRoutine: modeRoutine,
            isMorning: isMorning,
          );
          if (modeMessage == weeklyMessage) {
            // Unchanged day (e.g., 1st Retinol/AHA kept in gentle restart).
            continue;
          }

          final nextDay = DateTime(
            candidateDate.year,
            candidateDate.month,
            candidateDate.day + 1,
          );
          modeNotBeforeDate = _laterDate(modeNotBeforeDate, nextDay);

          if (dayIndex == 0 &&
              (todaySlotOverride != null || isSlotDoneToday)) {
            continue;
          }

          if (modeMessage != null) {
            modeOneShots.add(
              ModeOneShotPlan(
                id: irritationOneShotNotificationId(
                  dayIndex: dayIndex,
                  slot: slot,
                ),
                dayIndex: dayIndex,
                date: candidateDate,
                message: modeMessage,
              ),
            );
          }
        }
      }
    }

    final pauseFloor = isPausedToday ? pauseDate : null;
    final tomorrow =
        DateTime(todayDate.year, todayDate.month, todayDate.day + 1);
    final overrideFloor =
        todayDecision.weeklyAction == WeeklyAlarmAction.delayToNextWeek
            ? tomorrow
            : null;
    final weeklyNotBeforeDate = _laterDate(
      _laterDate(pauseFloor, overrideFloor),
      modeNotBeforeDate,
    );

    final WeeklyAlarmAction weeklyAction;
    if (weeklyMessage == null) {
      weeklyAction = WeeklyAlarmAction.none;
    } else if (todayDecision.weeklyAction == WeeklyAlarmAction.delayToNextWeek ||
        modeNotBeforeDate != null) {
      weeklyAction = WeeklyAlarmAction.delayToNextWeek;
    } else {
      weeklyAction = WeeklyAlarmAction.normal;
    }

    return WeekdaySlotSchedulePlan(
      weeklyAction: weeklyAction,
      weeklyNotBeforeDate: weeklyNotBeforeDate,
      modeOneShots: List<ModeOneShotPlan>.unmodifiable(modeOneShots),
      todayOverrideOneShot: todayDecision.oneShotMessage,
    );
  }

  /// Plans all 14 `(weekday, slot)` combinations for pure-Dart verification
  /// of alarm bounds and ID collision invariants.
  static List<WeekdaySlotSchedulePlan> planFullSchedule({
    required ReminderSettings settings,
    required RoutinePlan plan,
    required DateTime now,
    IrritationMode? irritationMode,
    DaySlotOverrides? todayOverride,
    DayRoutine? todayEffectiveRoutine,
    bool isMorningDoneToday = false,
    bool isNightDoneToday = false,
  }) {
    final result = <WeekdaySlotSchedulePlan>[];
    for (var weekday = 1; weekday <= 7; weekday++) {
      final isToday = weekday == now.weekday;
      result.add(
        planWeekdaySlotSchedule(
          weekday: weekday,
          slot: WidgetSlot.morning,
          slotEnabled: settings.morningEnabled,
          time: settings.morningTime,
          now: now,
          pausedUntil: settings.pausedUntil,
          plan: plan,
          irritationMode: irritationMode,
          todaySlotOverride: isToday ? todayOverride?.morning : null,
          todayEffectiveRoutine: isToday ? todayEffectiveRoutine : null,
          isSlotDoneToday: isToday && isMorningDoneToday,
        ),
      );
      result.add(
        planWeekdaySlotSchedule(
          weekday: weekday,
          slot: WidgetSlot.night,
          slotEnabled: settings.nightEnabled,
          time: settings.nightTime,
          now: now,
          pausedUntil: settings.pausedUntil,
          plan: plan,
          irritationMode: irritationMode,
          todaySlotOverride: isToday ? todayOverride?.night : null,
          todayEffectiveRoutine: isToday ? todayEffectiveRoutine : null,
          isSlotDoneToday: isToday && isNightDoneToday,
        ),
      );
    }
    return List<WeekdaySlotSchedulePlan>.unmodifiable(result);
  }

  /// Dedicated follow-up nudge ID for [slot] (`2147483104` Morning,
  /// `2147483105` Night; `AMPM-045`).
  static int followUpNotificationId(WidgetSlot slot) =>
      followUpIdBase + (slot == WidgetSlot.morning ? 0 : 1);

  static List<int> allFollowUpIds() => const [
        followUpIdBase,
        followUpIdBase + 1,
      ];

  /// Computes today's 30-minute follow-up nudge fire time for [slot], or
  /// `null` when disabled, paused, skipped, already done, empty, or already
  /// in the past (`AMPM-045`).
  static DateTime? computeFollowUpFireTime({
    required bool slotEnabled,
    required bool followUpEnabled,
    required bool isPaused,
    required bool isSlotSkippedToday,
    required bool isSlotDoneToday,
    required bool hasStepsToday,
    required ReminderTime slotTime,
    required DateTime now,
  }) {
    if (!slotEnabled ||
        !followUpEnabled ||
        isPaused ||
        isSlotSkippedToday ||
        isSlotDoneToday ||
        !hasStepsToday) {
      return null;
    }
    final slotDateTime = DateTime(
      now.year,
      now.month,
      now.day,
      slotTime.hour,
      slotTime.minute,
    );
    final fireAt = slotDateTime.add(followUpDelay);
    if (!fireAt.isAfter(now)) return null;
    return fireAt;
  }

  /// Neutral follow-up nudge message for [slot] (`AMPM-045`).
  static ReminderMessage followUpMessage(WidgetSlot slot) {
    final isMorning = slot == WidgetSlot.morning;
    return ReminderMessage(
      title: isMorning ? 'Morning routine check-in' : 'Night routine check-in',
      body: isMorning
          ? 'Still unchecked — tap Done when you finish your morning steps.'
          : 'Still unchecked — tap Done when you finish your night steps.',
    );
  }

  /// Computes the next fire time for the optional midday sunscreen reapply
  /// reminder (`AMPM-047`), respecting [pausedUntil], or `null` when disabled.
  static DateTime? computeSunscreenReapplyFireTime({
    required bool enabled,
    required ReminderTime time,
    required DateTime now,
    DateTime? pausedUntil,
  }) {
    if (!enabled) return null;
    var startDay = DateTime(now.year, now.month, now.day);
    if (pausedUntil != null) {
      final resumeDay =
          DateTime(pausedUntil.year, pausedUntil.month, pausedUntil.day);
      if (resumeDay.isAfter(startDay)) {
        startDay = resumeDay;
      }
    }
    var scheduled = DateTime(
      startDay.year,
      startDay.month,
      startDay.day,
      time.hour,
      time.minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = DateTime(
        scheduled.year,
        scheduled.month,
        scheduled.day + 1,
        time.hour,
        time.minute,
      );
    }
    return scheduled;
  }

  /// Computes today's evening "streak at risk" prompt fire time (`AMPM-048`),
  /// or `null` when disabled, paused, already done, fully skipped, empty, or
  /// already in the past.
  static DateTime? computeStreakReminderFireTime({
    required bool enabled,
    required bool isPaused,
    required bool isTodayDone,
    required bool isTodayFullySkipped,
    required bool hasAnyStepsToday,
    required ReminderTime time,
    required DateTime now,
  }) {
    if (!enabled ||
        isPaused ||
        isTodayDone ||
        isTodayFullySkipped ||
        !hasAnyStepsToday) {
      return null;
    }
    final fireAt = DateTime(
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (!fireAt.isAfter(now)) return null;
    return fireAt;
  }

  static int _utcDaysBetween(DateTime from, DateTime to) {
    final a = DateTime.utc(from.year, from.month, from.day);
    final b = DateTime.utc(to.year, to.month, to.day);
    return b.difference(a).inDays;
  }

  static DateTime? _laterDate(DateTime? a, DateTime? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a.isAfter(b) ? a : b;
  }
}
