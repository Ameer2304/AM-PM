import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

final routineReminderServiceProvider = Provider<RoutineReminderService>((ref) {
  final notificationService = ref.read(notificationServiceProvider);
  return RoutineReminderService(notificationService);
});

/// Schedules and cancels the 14 weekday Morning/Night routine reminders plus
/// bounded one-shots for today overrides (`2147483102..2147483103`) and
/// Irritation Mode / gentle restart (`2147483200..2147483273`), without
/// disturbing product expiry notifications.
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
  /// one-shots + 74 irritation-mode one-shot IDs) and schedules weekly alarms
  /// using the PLANNED routine text. Serialized and never throws.
  Future<void> reschedule({
    required ReminderSettings settings,
    required RoutinePlan plan,
    IrritationMode? irritationMode,
    DaySlotOverrides? todayOverride,
    DayRoutine? todayEffectiveRoutine,
    bool isMorningDoneToday = false,
    bool isNightDoneToday = false,
  }) {
    _pendingOp = _pendingOp.then(
      (_) => _rescheduleInternal(
        settings: settings,
        plan: plan,
        irritationMode: irritationMode,
        todayOverride: todayOverride,
        todayEffectiveRoutine: todayEffectiveRoutine,
        isMorningDoneToday: isMorningDoneToday,
        isNightDoneToday: isNightDoneToday,
      ),
    );
    return _pendingOp;
  }

  Future<void> _rescheduleInternal({
    required ReminderSettings settings,
    required RoutinePlan plan,
    IrritationMode? irritationMode,
    DaySlotOverrides? todayOverride,
    DayRoutine? todayEffectiveRoutine,
    required bool isMorningDoneToday,
    required bool isNightDoneToday,
  }) async {
    try {
      for (final id in ReminderMessageBuilder.allReminderIds()) {
        await _notificationService.cancelNotificationById(id);
      }
      // Always clear prior today-only override one-shots and irritation-mode
      // one-shots so ending early, updating, pausing, disabling, Done, or
      // midnight refresh never leaves a stale alarm.
      for (final id in RoutineNotificationActions.allOverrideOneShotIds()) {
        await _notificationService.cancelNotificationById(id);
      }
      for (final id in RoutineNotificationActions.allIrritationOneShotIds()) {
        await _notificationService.cancelNotificationById(id);
      }
      for (final id in RoutineNotificationActions.allFollowUpIds()) {
        await _notificationService.cancelNotificationById(id);
      }
      await _notificationService.cancelNotificationById(
        RoutineNotificationActions.sunscreenReapplyNotificationId,
      );
      await _notificationService.cancelNotificationById(
        RoutineNotificationActions.streakReminderNotificationId,
      );

      final now = _nowProvider();
      final isPaused = settings.isPausedOn(now);
      final isMorningSkippedToday = todayOverride?.isMorningSkipped == true;
      final isNightSkippedToday = todayOverride?.isNightSkipped == true;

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

      if (!settings.hasAnyReminderEnabled) {
        return;
      }

      final canExact = await _notificationService.canScheduleExactAlarms();
      final scheduleMode = canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      if (settings.morningEnabled || settings.nightEnabled) {
        for (var weekday = 1; weekday <= 7; weekday++) {
          final dayRoutine = plan.days[weekday];
          if (dayRoutine == null) continue;
          final isTodayWeekday = weekday == now.weekday;

          await _scheduleSlot(
            weekday: weekday,
            slot: WidgetSlot.morning,
            slotEnabled: settings.morningEnabled,
            pausedUntil: settings.pausedUntil,
            time: settings.effectiveTimeFor(
              weekday: weekday,
              isMorning: true,
            ),
            now: now,
            scheduleMode: scheduleMode,
            plan: plan,
            irritationMode: irritationMode,
            weeklyDayRoutine: dayRoutine,
            todaySlotOverride: isTodayWeekday ? todayOverride?.morning : null,
            todayEffectiveRoutine:
                isTodayWeekday ? todayEffectiveRoutine : null,
            isSlotDoneToday: isTodayWeekday && isMorningDoneToday,
          );

          await _scheduleSlot(
            weekday: weekday,
            slot: WidgetSlot.night,
            slotEnabled: settings.nightEnabled,
            pausedUntil: settings.pausedUntil,
            time: settings.effectiveTimeFor(
              weekday: weekday,
              isMorning: false,
            ),
            now: now,
            scheduleMode: scheduleMode,
            plan: plan,
            irritationMode: irritationMode,
            weeklyDayRoutine: dayRoutine,
            todaySlotOverride: isTodayWeekday ? todayOverride?.night : null,
            todayEffectiveRoutine:
                isTodayWeekday ? todayEffectiveRoutine : null,
            isSlotDoneToday: isTodayWeekday && isNightDoneToday,
          );
        }
      }

      final effectiveToday =
          todayEffectiveRoutine ?? plan.forDate(DateTime(now.year, now.month, now.day));
      final hasAmStepsToday = effectiveToday.am.isNotEmpty;
      final hasPmStepsToday = effectiveToday.pm.isNotEmpty;

      // AMPM-045: 30-minute follow-up nudges for unchecked Morning/Night slots.
      for (final slot in const [WidgetSlot.morning, WidgetSlot.night]) {
        final isMorning = slot == WidgetSlot.morning;
        final followUpAt = RoutineNotificationActions.computeFollowUpFireTime(
          slotEnabled:
              isMorning ? settings.morningEnabled : settings.nightEnabled,
          followUpEnabled: settings.followUpEnabled,
          isPaused: isPaused,
          isSlotSkippedToday:
              isMorning ? isMorningSkippedToday : isNightSkippedToday,
          isSlotDoneToday: isMorning ? isMorningDoneToday : isNightDoneToday,
          hasStepsToday: isMorning ? hasAmStepsToday : hasPmStepsToday,
          slotTime: settings.effectiveTimeFor(
            weekday: now.weekday,
            isMorning: isMorning,
          ),
          now: now,
        );
        final followUpInQuietHours = followUpAt != null &&
            settings.isInQuietHours(
              ReminderTime(hour: followUpAt.hour, minute: followUpAt.minute),
            );
        if (followUpAt != null && !followUpInQuietHours) {
          final msg = RoutineNotificationActions.followUpMessage(slot);
          await _notificationService.scheduleWeeklyRoutineReminder(
            id: RoutineNotificationActions.followUpNotificationId(slot),
            title: msg.title,
            body: msg.body,
            scheduledDate: tz.TZDateTime(
              now.location,
              followUpAt.year,
              followUpAt.month,
              followUpAt.day,
              followUpAt.hour,
              followUpAt.minute,
            ),
            scheduleMode: scheduleMode,
            payload: RoutineNotificationActions.payloadForSlot(slot),
            repeatWeekly: false,
            delayFirstFire: false,
          );
        }
      }

      // AMPM-047: Optional midday sunscreen reapply reminder.
      final spfFireAt =
          RoutineNotificationActions.computeSunscreenReapplyFireTime(
        enabled: settings.sunscreenReapplyEnabled,
        time: settings.resolveTimeOutsideQuietHours(
          settings.sunscreenReapplyTime,
        ),
        now: now,
        pausedUntil: settings.pausedUntil,
      );
      if (spfFireAt != null) {
        await _notificationService.scheduleRoutinePrompt(
          id: RoutineNotificationActions.sunscreenReapplyNotificationId,
          title: RoutineNotificationActions.sunscreenReapplyTitle,
          body: RoutineNotificationActions.sunscreenReapplyBody,
          scheduledDate: tz.TZDateTime(
            now.location,
            spfFireAt.year,
            spfFireAt.month,
            spfFireAt.day,
            spfFireAt.hour,
            spfFireAt.minute,
          ),
          scheduleMode: scheduleMode,
          payload: LocalNotificationService.payloadRoutineMorning,
          repeatDaily: !isPaused,
        );
      }

      // AMPM-048: Optional evening "streak at risk" prompt (neutral wording).
      final isTodayDone = (!hasAmStepsToday || isMorningDoneToday) &&
          (!hasPmStepsToday || isNightDoneToday) &&
          (hasAmStepsToday || hasPmStepsToday);
      final isTodayFullySkipped = isMorningSkippedToday && isNightSkippedToday;
      final streakFireAt =
          RoutineNotificationActions.computeStreakReminderFireTime(
        enabled: settings.streakReminderEnabled,
        isPaused: isPaused,
        isTodayDone: isTodayDone,
        isTodayFullySkipped: isTodayFullySkipped,
        hasAnyStepsToday: hasAmStepsToday || hasPmStepsToday,
        time: settings.resolveTimeOutsideQuietHours(
          settings.streakReminderTime,
        ),
        now: now,
      );
      if (streakFireAt != null) {
        await _notificationService.scheduleRoutinePrompt(
          id: RoutineNotificationActions.streakReminderNotificationId,
          title: RoutineNotificationActions.streakReminderTitle,
          body: RoutineNotificationActions.streakReminderBody,
          scheduledDate: tz.TZDateTime(
            now.location,
            streakFireAt.year,
            streakFireAt.month,
            streakFireAt.day,
            streakFireAt.hour,
            streakFireAt.minute,
          ),
          scheduleMode: scheduleMode,
          payload: LocalNotificationService.payloadRoutineNight,
          repeatDaily: false,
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
    required WidgetSlot slot,
    required bool slotEnabled,
    required DateTime? pausedUntil,
    required ReminderTime time,
    required tz.TZDateTime now,
    required AndroidScheduleMode scheduleMode,
    required RoutinePlan plan,
    required IrritationMode? irritationMode,
    required DayRoutine weeklyDayRoutine,
    required SlotOverride? todaySlotOverride,
    required DayRoutine? todayEffectiveRoutine,
    required bool isSlotDoneToday,
  }) async {
    final isMorning = slot == WidgetSlot.morning;
    final weeklyMessage = ReminderMessageBuilder.build(
      dayRoutine: weeklyDayRoutine,
      isMorning: isMorning,
    );

    final slotPlan = RoutineNotificationActions.planWeekdaySlotSchedule(
      weekday: weekday,
      slot: slot,
      slotEnabled: slotEnabled,
      time: time,
      now: now,
      pausedUntil: pausedUntil,
      plan: plan,
      irritationMode: irritationMode,
      todaySlotOverride: todaySlotOverride,
      todayEffectiveRoutine: todayEffectiveRoutine,
      isSlotDoneToday: isSlotDoneToday,
    );

    final payload = RoutineNotificationActions.payloadForSlot(slot);
    final normalDate = nextInstanceOfWeekdayAndTime(
      weekday: weekday,
      hour: time.hour,
      minute: time.minute,
      now: now,
    );

    if (slotPlan.weeklyAction != WeeklyAlarmAction.none &&
        weeklyMessage != null) {
      final scheduledDate = nextInstanceOfWeekdayAndTime(
        weekday: weekday,
        hour: time.hour,
        minute: time.minute,
        now: now,
        notBeforeDate: slotPlan.weeklyNotBeforeDate,
      );

      // Weekly alarm always uses the PLANNED message and keeps weekly
      // repetition even when delayed by a pause, skip, today override, or
      // irritation mode / gentle restart.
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

    for (final oneShot in slotPlan.modeOneShots) {
      final fireAt = tz.TZDateTime(
        now.location,
        oneShot.date.year,
        oneShot.date.month,
        oneShot.date.day,
        time.hour,
        time.minute,
      );
      await _notificationService.scheduleWeeklyRoutineReminder(
        id: oneShot.id,
        title: oneShot.message.title,
        body: oneShot.message.body,
        scheduledDate: fireAt,
        scheduleMode: scheduleMode,
        payload: payload,
        repeatWeekly: false,
        delayFirstFire: false,
      );
    }

    final todayOneShot = slotPlan.todayOverrideOneShot;
    if (todayOneShot != null) {
      await _notificationService.scheduleWeeklyRoutineReminder(
        id: RoutineNotificationActions.overrideOneShotNotificationId(slot),
        title: todayOneShot.title,
        body: todayOneShot.body,
        scheduledDate: normalDate,
        scheduleMode: scheduleMode,
        payload: payload,
        repeatWeekly: false,
        delayFirstFire: false,
      );
    }
  }
}
