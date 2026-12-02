import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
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

  Future<void> _pendingOp = Future<void>.value();

  RoutineReminderService(this._notificationService);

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
  Future<void> reschedule({
    required ReminderSettings settings,
    required RoutinePlan plan,
  }) {
    _pendingOp = _pendingOp.then(
      (_) => _rescheduleInternal(settings: settings, plan: plan),
    );
    return _pendingOp;
  }

  Future<void> _rescheduleInternal({
    required ReminderSettings settings,
    required RoutinePlan plan,
  }) async {
    try {
      for (final id in ReminderMessageBuilder.allReminderIds()) {
        await _notificationService.cancelNotificationById(id);
      }

      final now = tz.TZDateTime.now(tz.local);
      final isPaused = settings.isPausedOn(now);
      // Cancel pending one-shot snoozes whenever reminders are paused or the
      // slot is disabled, without disturbing an active snooze on normal open.
      if (!settings.morningEnabled || isPaused) {
        await _notificationService.cancelNotificationById(
          RoutineNotificationActions.snoozeNotificationId(WidgetSlot.morning),
        );
      }
      if (!settings.nightEnabled || isPaused) {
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
      final notBeforeDate = isPaused ? settings.pausedUntil : null;

      for (var weekday = 1; weekday <= 7; weekday++) {
        final dayRoutine = plan.days[weekday];
        if (dayRoutine == null) continue;

        if (settings.morningEnabled) {
          final message = ReminderMessageBuilder.build(
            dayRoutine: dayRoutine,
            isMorning: true,
          );
          if (message != null) {
            final normalDate = nextInstanceOfWeekdayAndTime(
              weekday: weekday,
              hour: settings.morningTime.hour,
              minute: settings.morningTime.minute,
              now: now,
            );
            final scheduledDate = nextInstanceOfWeekdayAndTime(
              weekday: weekday,
              hour: settings.morningTime.hour,
              minute: settings.morningTime.minute,
              now: now,
              notBeforeDate: notBeforeDate,
            );
            // Keep weekly repetition even when delayed by a pause so alarms
            // resume automatically after pausedUntil without opening the app.
            await _notificationService.scheduleWeeklyRoutineReminder(
              id: ReminderMessageBuilder.notificationId(
                weekday: weekday,
                slot: ReminderMessageBuilder.morningSlot,
              ),
              title: message.title,
              body: message.body,
              scheduledDate: scheduledDate,
              scheduleMode: scheduleMode,
              payload: LocalNotificationService.payloadRoutineMorning,
              repeatWeekly: true,
              delayFirstFire: scheduledDate != normalDate,
            );
          }
        }

        if (settings.nightEnabled) {
          final message = ReminderMessageBuilder.build(
            dayRoutine: dayRoutine,
            isMorning: false,
          );
          if (message != null) {
            final normalDate = nextInstanceOfWeekdayAndTime(
              weekday: weekday,
              hour: settings.nightTime.hour,
              minute: settings.nightTime.minute,
              now: now,
            );
            final scheduledDate = nextInstanceOfWeekdayAndTime(
              weekday: weekday,
              hour: settings.nightTime.hour,
              minute: settings.nightTime.minute,
              now: now,
              notBeforeDate: notBeforeDate,
            );
            await _notificationService.scheduleWeeklyRoutineReminder(
              id: ReminderMessageBuilder.notificationId(
                weekday: weekday,
                slot: ReminderMessageBuilder.nightSlot,
              ),
              title: message.title,
              body: message.body,
              scheduledDate: scheduledDate,
              scheduleMode: scheduleMode,
              payload: LocalNotificationService.payloadRoutineNight,
              repeatWeekly: true,
              delayFirstFire: scheduledDate != normalDate,
            );
          }
        }
      }
    } catch (e) {
      AppLogger.logWarning(
        'Error rescheduling routine reminders: $e',
        tag: 'RoutineReminderService',
      );
    }
  }
}
