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

  /// Cancels only this feature's reminder IDs and schedules weekly alarms for
  /// every enabled slot whose weekday has steps. Serialized and never throws.
  ///
  /// When [todayOverride] skips a slot for today, that single alarm is delayed
  /// to next week (`delayFirstFire: true`) using the weekly planned message so
  /// all 14 weekly IDs stay present while today's fire is suppressed. When
  /// [todayEffectiveRoutine] reflects a swap or active skip before today's
  /// reminder fires, only today's notification text changes.
  Future<void> reschedule({
    required ReminderSettings settings,
    required RoutinePlan plan,
    DaySlotOverrides? todayOverride,
    DayRoutine? todayEffectiveRoutine,
  }) {
    _pendingOp = _pendingOp.then(
      (_) => _rescheduleInternal(
        settings: settings,
        plan: plan,
        todayOverride: todayOverride,
        todayEffectiveRoutine: todayEffectiveRoutine,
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
  }) async {
    try {
      for (final id in ReminderMessageBuilder.allReminderIds()) {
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

        if (settings.morningEnabled) {
          await _scheduleSlot(
            weekday: weekday,
            isMorning: true,
            time: settings.morningTime,
            now: now,
            scheduleMode: scheduleMode,
            pauseNotBefore: pauseNotBefore,
            tomorrow: tomorrow,
            weeklyDayRoutine: dayRoutine,
            isSkippedToday: isTodayWeekday && isMorningSkippedToday,
            todayEffectiveRoutine:
                isTodayWeekday ? todayEffectiveRoutine : null,
          );
        }

        if (settings.nightEnabled) {
          await _scheduleSlot(
            weekday: weekday,
            isMorning: false,
            time: settings.nightTime,
            now: now,
            scheduleMode: scheduleMode,
            pauseNotBefore: pauseNotBefore,
            tomorrow: tomorrow,
            weeklyDayRoutine: dayRoutine,
            isSkippedToday: isTodayWeekday && isNightSkippedToday,
            todayEffectiveRoutine:
                isTodayWeekday ? todayEffectiveRoutine : null,
          );
        }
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
    required ReminderTime time,
    required tz.TZDateTime now,
    required AndroidScheduleMode scheduleMode,
    required DateTime? pauseNotBefore,
    required DateTime tomorrow,
    required DayRoutine weeklyDayRoutine,
    required bool isSkippedToday,
    required DayRoutine? todayEffectiveRoutine,
  }) async {
    final weeklyMessage = ReminderMessageBuilder.build(
      dayRoutine: weeklyDayRoutine,
      isMorning: isMorning,
    );
    if (weeklyMessage == null) return;

    final normalDate = nextInstanceOfWeekdayAndTime(
      weekday: weekday,
      hour: time.hour,
      minute: time.minute,
      now: now,
    );

    var slotNotBefore = pauseNotBefore;
    if (isSkippedToday) {
      slotNotBefore = _laterDate(slotNotBefore, tomorrow);
    }

    var scheduledDate = nextInstanceOfWeekdayAndTime(
      weekday: weekday,
      hour: time.hour,
      minute: time.minute,
      now: now,
      notBeforeDate: slotNotBefore,
    );

    var message = weeklyMessage;
    if (!isSkippedToday &&
        todayEffectiveRoutine != null &&
        _isSameDay(scheduledDate, now)) {
      final effectiveMessage = ReminderMessageBuilder.build(
        dayRoutine: todayEffectiveRoutine,
        isMorning: isMorning,
      );
      if (effectiveMessage != null) {
        message = effectiveMessage;
      } else {
        // Override removed every step for today (e.g. active-only slot); skip
        // today's fire and keep next week's planned alarm armed.
        scheduledDate = nextInstanceOfWeekdayAndTime(
          weekday: weekday,
          hour: time.hour,
          minute: time.minute,
          now: now,
          notBeforeDate: _laterDate(slotNotBefore, tomorrow),
        );
      }
    }

    // Keep weekly repetition even when delayed by a pause or single-day skip so
    // alarms resume automatically without opening the app.
    await _notificationService.scheduleWeeklyRoutineReminder(
      id: ReminderMessageBuilder.notificationId(
        weekday: weekday,
        slot: isMorning
            ? ReminderMessageBuilder.morningSlot
            : ReminderMessageBuilder.nightSlot,
      ),
      title: message.title,
      body: message.body,
      scheduledDate: scheduledDate,
      scheduleMode: scheduleMode,
      payload: isMorning
          ? LocalNotificationService.payloadRoutineMorning
          : LocalNotificationService.payloadRoutineNight,
      repeatWeekly: true,
      delayFirstFire: scheduledDate != normalDate,
    );
  }
}
