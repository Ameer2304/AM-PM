import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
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
/// swapped or active-skipped text). When a single-day override changes today's
/// message before today's reminder time, the weekly alarm is delayed to next
/// week and [oneShotMessage] is scheduled once for today.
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

/// Pure-Dart logic for routine reminder notification actions, payloads,
/// snooze IDs/fire times, and snooze eligibility.
class RoutineNotificationActions {
  const RoutineNotificationActions._();

  static const String doneActionId = 'routine_done';
  static const String snoozeActionId = 'routine_snooze';

  static const String doneActionLabel = 'Done';
  static const String snoozeActionLabel = 'Snooze 15 min';

  /// Base ID for one-shot snooze notifications (`2147483100` = Morning,
  /// `2147483101` = Night). Disjoint from product IDs (`1..2147482999`), the
  /// 14 weekly routine reminder IDs (`2147483002..2147483015`), and override
  /// one-shot IDs (`2147483102..2147483103`).
  static const int snoozeIdBase = 2147483100;

  /// Base ID for today-only override one-shot notifications (`2147483102` =
  /// Morning, `2147483103` = Night). Used when a swap or active-skip changes
  /// today's reminder text so the repeating weekly alarm stays planned.
  static const int overrideOneShotIdBase = 2147483102;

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
  ///
  /// Keeps backwards compatibility with `1.4.1` payloads (`routine:morning`,
  /// `routine:night`) and safely returns `null` for expiry or unknown payloads.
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
  /// `2147483101` night). Reusing the slot ID guarantees a second snooze
  /// replaces the first.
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

  /// Pure decision for scheduling one `(weekday, slot)` routine reminder.
  ///
  /// The repeating weekly alarm ALWAYS carries [weeklyMessage] (planned plan).
  /// When a today-only override (`swap_*` or `skipActive`) changes today's text
  /// before today's reminder time and reminders are active and unpaused, the
  /// weekly alarm is delayed to next week and a single one-shot notification
  /// carries [effectiveTodayMessage] today (unless [isSlotDoneToday] is true).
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
}
