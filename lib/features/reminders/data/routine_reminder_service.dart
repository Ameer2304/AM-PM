import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

final routineReminderServiceProvider = Provider<RoutineReminderService>((ref) {
  final notificationService = ref.read(notificationServiceProvider);
  return RoutineReminderService(notificationService);
});

/// Schedules and cancels the 14 weekday Morning/Night routine reminders
/// without disturbing product expiry notifications.
class RoutineReminderService {
  final LocalNotificationService _notificationService;
  final tz.TZDateTime Function() _nowProvider;

  Future<void> _pendingOp = Future<void>.value();

  RoutineReminderService(
    this._notificationService, {
    tz.TZDateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? (() => tz.TZDateTime.now(tz.local));

  /// Computes the next future [tz.TZDateTime] matching [weekday] (1=Mon..7=Sun)
  /// at [hour]:[minute] in [now.location].
  ///
  /// When [notBeforeDate] is provided, the returned timestamp is guaranteed to
  /// be strictly after [now] AND on or after midnight of [notBeforeDate].
  static tz.TZDateTime nextInstanceOfWeekdayAndTime({
    required int weekday,
    required int hour,
    required int minute,
    required tz.TZDateTime now,
    DateTime? notBeforeDate,
  }) {
    final pauseFloor = notBeforeDate != null
        ? tz.TZDateTime(
            now.location,
            notBeforeDate.year,
            notBeforeDate.month,
            notBeforeDate.day,
          )
        : null;

    var startDay = tz.TZDateTime(now.location, now.year, now.month, now.day);
    if (pauseFloor != null && pauseFloor.isAfter(startDay)) {
      startDay = pauseFloor;
    }

    var scheduled = tz.TZDateTime(
      now.location,
      startDay.year,
      startDay.month,
      startDay.day,
      hour,
      minute,
    );

    while (scheduled.weekday != weekday ||
        !scheduled.isAfter(now) ||
        (pauseFloor != null && scheduled.isBefore(pauseFloor))) {
      scheduled = tz.TZDateTime(
        now.location,
        scheduled.year,
        scheduled.month,
        scheduled.day + 1,
        hour,
        minute,
      );
    }
    return scheduled;
  }

  /// Cancels only this feature's reminder IDs (14 weekly + 2 override
  /// one-shots) and schedules weekly alarms using the PLANNED routine text.
  /// Serialized and never throws.
  ///
  /// When [todayOverride] skips a slot for today, that weekly alarm is delayed
  /// to next week (`delayFirstFire: true`). When [todayOverride] swaps or skips
  /// an active and changes today's text before the reminder time, the weekly
  /// alarm is delayed to next week with the PLANNED text and ONE one-shot
  /// notification (`2147483102` morning / `2147483103` night) is scheduled for
  /// today with the effective text.
  Future<void> reschedule({
    required ReminderSettings settings,
    required RoutinePlan plan,
    DaySlotOverrides? todayOverride,
    DayRoutine? todayEffectiveRoutine,
    bool isMorningDoneToday = false,
    bool isNightDoneToday = false,
  }) {
    _pendingOp = _pendingOp.then(
      (_) => _rescheduleInternal(
        settings: settings,
        plan: plan,
        todayOverride: todayOverride,
        todayEffectiveRoutine: todayEffectiveRoutine,
        isMorningDoneToday: isMorningDoneToday,
        isNightDoneToday: isNightDoneToday,
      ),
    );
    return _pendingOp;
  }

  static bool _isSameDay(tz.TZDateTime a, tz.TZDateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static DateTime? _laterDate(DateTime? a, DateTime? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a.isAfter(b) ? a : b;
  }

  Future<void> _rescheduleInternal({
    required ReminderSettings settings,
    required RoutinePlan plan,
    DaySlotOverrides? todayOverride,
    DayRoutine? todayEffectiveRoutine,
    required bool isMorningDoneToday,
    required bool isNightDoneToday,
  }) async {
    try {
      for (final id in ReminderMessageBuilder.allReminderIds()) {
        await _notificationService.cancelNotificationById(id);
      }
      // Always clear prior today-only override one-shots so Undo, Skip,
      // Pause, Disable, Done, or midnight refresh never leaves a stale alarm.
      for (final id in RoutineNotificationActions.allOverrideOneShotIds()) {
        await _notificationService.cancelNotificationById(id);
      }

      final now = _nowProvider();
      final isPaused = settings.isPausedOn(now);
      final isMorningSkippedToday = todayOverride?.isMorningSkipped == true;
      final isNightSkippedToday = todayOverride?.isNightSkipped == true;

      // Cancel pending one-shot snoozes whenever reminders are paused, the
      // slot is disabled, or the slot is skipped for today.
      if (!settings.morningEnabled || isPaused || isMorningSkippedToday) {
        await _notificationService.cancelNotificationById(
          RoutineNotificationActions.snoozeNotificationId(WidgetSlot.morning),
        );
      }
      if (!settings.nightEnabled || isPaused || isNightSkippedToday) {
        await _notificationService.cancelNotificationById(
          RoutineNotificationActions.snoozeNotificationId(WidgetSlot.night),
        );
      }

      if (!settings.morningEnabled && !settings.nightEnabled) {
        return;
      }

      final canExact = await _notificationService.canScheduleExactAlarms();
      final scheduleMode = canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
      final pauseNotBefore = isPaused ? settings.pausedUntil : null;
      final tomorrow = DateTime(now.year, now.month, now.day + 1);

      for (var weekday = 1; weekday <= 7; weekday++) {
        final dayRoutine = plan.days[weekday];
        if (dayRoutine == null) continue;
        final isTodayWeekday = weekday == now.weekday;

        await _scheduleSlot(
          weekday: weekday,
          isMorning: true,
          slotEnabled: settings.morningEnabled,
          isPaused: isPaused,
          time: settings.morningTime,
          now: now,
          scheduleMode: scheduleMode,
          pauseNotBefore: pauseNotBefore,
          tomorrow: tomorrow,
          weeklyDayRoutine: dayRoutine,
          isTodayWeekday: isTodayWeekday,
          todaySlotOverride: isTodayWeekday ? todayOverride?.morning : null,
          todayEffectiveRoutine:
              isTodayWeekday ? todayEffectiveRoutine : null,
          isSlotDoneToday: isTodayWeekday && isMorningDoneToday,
        );

        await _scheduleSlot(
          weekday: weekday,
          isMorning: false,
          slotEnabled: settings.nightEnabled,
          isPaused: isPaused,
          time: settings.nightTime,
          now: now,
          scheduleMode: scheduleMode,
          pauseNotBefore: pauseNotBefore,
          tomorrow: tomorrow,
          weeklyDayRoutine: dayRoutine,
          isTodayWeekday: isTodayWeekday,
          todaySlotOverride: isTodayWeekday ? todayOverride?.night : null,
          todayEffectiveRoutine:
              isTodayWeekday ? todayEffectiveRoutine : null,
          isSlotDoneToday: isTodayWeekday && isNightDoneToday,
        );
      }
    } catch (e) {
      AppLogger.logWarning(
        'Error rescheduling routine reminders: $e',
        tag: 'RoutineReminderService',
      );
    }
  }

  Future<void> _scheduleSlot({
    required int weekday,
    required bool isMorning,
    required bool slotEnabled,
    required bool isPaused,
    required ReminderTime time,
    required tz.TZDateTime now,
    required AndroidScheduleMode scheduleMode,
    required DateTime? pauseNotBefore,
    required DateTime tomorrow,
    required DayRoutine weeklyDayRoutine,
    required bool isTodayWeekday,
    required SlotOverride? todaySlotOverride,
    required DayRoutine? todayEffectiveRoutine,
    required bool isSlotDoneToday,
  }) async {
    final slot = isMorning ? WidgetSlot.morning : WidgetSlot.night;
    final weeklyMessage = ReminderMessageBuilder.build(
      dayRoutine: weeklyDayRoutine,
      isMorning: isMorning,
    );
    final effectiveTodayMessage = isTodayWeekday && todayEffectiveRoutine != null
        ? ReminderMessageBuilder.build(
            dayRoutine: todayEffectiveRoutine,
            isMorning: isMorning,
          )
        : null;

    final normalDate = nextInstanceOfWeekdayAndTime(
      weekday: weekday,
      hour: time.hour,
      minute: time.minute,
      now: now,
    );
    final timeHasPassedToday = isTodayWeekday && !_isSameDay(normalDate, now);

    final decision = RoutineNotificationActions.decideSlotSchedule(
      slotEnabled: slotEnabled,
      isPaused: isPaused,
      isTodayWeekday: isTodayWeekday,
      timeHasPassedToday: timeHasPassedToday,
      todayOverride: todaySlotOverride,
      weeklyMessage: weeklyMessage,
      effectiveTodayMessage: effectiveTodayMessage,
      isSlotDoneToday: isSlotDoneToday,
    );

    final payload = RoutineNotificationActions.payloadForSlot(slot);

    if (decision.weeklyAction != WeeklyAlarmAction.none &&
        weeklyMessage != null) {
      final slotNotBefore =
          decision.weeklyAction == WeeklyAlarmAction.delayToNextWeek
              ? _laterDate(pauseNotBefore, tomorrow)
              : pauseNotBefore;
      final scheduledDate = nextInstanceOfWeekdayAndTime(
        weekday: weekday,
        hour: time.hour,
        minute: time.minute,
        now: now,
        notBeforeDate: slotNotBefore,
      );

      // Weekly alarm always uses the PLANNED message and keeps weekly
      // repetition even when delayed by a pause, skip, or today-only override.
      await _notificationService.scheduleWeeklyRoutineReminder(
        id: ReminderMessageBuilder.notificationId(
          weekday: weekday,
          slot: isMorning
              ? ReminderMessageBuilder.morningSlot
              : ReminderMessageBuilder.nightSlot,
        ),
        title: weeklyMessage.title,
        body: weeklyMessage.body,
        scheduledDate: scheduledDate,
        scheduleMode: scheduleMode,
        payload: payload,
        repeatWeekly: true,
        delayFirstFire: scheduledDate != normalDate,
      );
    }

    final oneShotMessage = decision.oneShotMessage;
    if (oneShotMessage != null) {
      await _notificationService.scheduleWeeklyRoutineReminder(
        id: RoutineNotificationActions.overrideOneShotNotificationId(slot),
        title: oneShotMessage.title,
        body: oneShotMessage.body,
        scheduledDate: normalDate,
        scheduleMode: scheduleMode,
        payload: payload,
        repeatWeekly: false,
        delayFirstFire: false,
      );
    }
  }
}
