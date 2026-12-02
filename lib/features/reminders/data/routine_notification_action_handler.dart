import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/data/routine_reminder_service.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/routine_engine.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

/// Port name registered by the live UI isolate so notification actions tapped
/// while the app is running in the background can update Riverpod and the
/// home screen widget directly without opening Hive from a second isolate.
const String notificationActionSyncPortName = 'am_pm_notification_action_sync';

/// Maximum time the background isolate waits for the live UI isolate before
/// falling back to direct headless Hive persistence.
const int notificationActionSyncTimeoutMs = 1500;

Future<void> _backgroundActionQueue = Future<void>.value();
bool _backgroundHiveInitialized = false;

/// Top-level background callback registered with `flutter_local_notifications`
/// for non-UI routine reminder actions ("Done" and "Snooze 15 min").
@pragma('vm:entry-point')
void onDidReceiveBackgroundNotificationResponse(
  NotificationResponse response,
) {
  _backgroundActionQueue = _backgroundActionQueue
      .then((_) => _processBackgroundResponse(response))
      .catchError((Object e) {
    AppLogger.logError(
      'Unhandled error in background notification action: $e',
      tag: 'NotificationAction',
    );
  });
}

Future<void> _processBackgroundResponse(NotificationResponse response) async {
  final action = RoutineNotificationActions.parseActionId(response.actionId);
  final slot = RoutineNotificationActions.slotFromPayload(response.payload);
  if (action == null || slot == null) return;

  // Prefer the live UI isolate when available so Hive stays single-isolate and
  // Today, History, and the home screen widget refresh immediately.
  final livePort = IsolateNameServer.lookupPortByName(
    notificationActionSyncPortName,
  );
  if (livePort != null) {
    final replyPort = ReceivePort();
    try {
      livePort.send(<String, Object?>{
        'actionId': response.actionId,
        'payload': response.payload,
        'notificationId': response.id,
        'sentAtMs': DateTime.now().millisecondsSinceEpoch,
        'replyPort': replyPort.sendPort,
      });
      final handled = await replyPort.first.timeout(
        const Duration(milliseconds: notificationActionSyncTimeoutMs),
        onTimeout: () => false,
      );
      if (handled == true) {
        return;
      }
    } catch (e) {
      AppLogger.logWarning(
        'Live UI isolate handoff failed ($e); falling back to headless Hive',
        tag: 'NotificationAction',
      );
    } finally {
      replyPort.close();
    }
  }

  await _handleActionHeadless(
    action: action,
    slot: slot,
    notificationId: response.id,
  );
}

Future<void> _handleActionHeadless({
  required RoutineNotificationAction action,
  required WidgetSlot slot,
  required int? notificationId,
}) async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!_backgroundHiveInitialized) {
    await Hive.initFlutter();
    _backgroundHiveInitialized = true;
  }
  if (Hive.isBoxOpen(localCacheBox)) {
    await Hive.box(localCacheBox).close();
  }
  await Hive.openBox(localCacheBox);

  try {
    final session = SessionManager();
    final now = DateTime.now();

    final products = _readProducts(session);
    final routineConfig = _readRoutineConfig(session);
    final plan = RoutineEngine.generate(
      products,
      today: now,
      config: routineConfig,
    );
    final dayRoutine = plan.forDate(now);
    final logs = _readLogs(session);
    final reminderSettings = _readReminderSettings(session);

    final plugin = FlutterLocalNotificationsPlugin();

    switch (action) {
      case RoutineNotificationAction.done:
        final updatedLogs = WidgetSummaryBuilder.markSlotDone(
          logs: logs,
          date: now,
          slot: slot,
          dayRoutine: dayRoutine,
        );
        if (!identical(updatedLogs, logs)) {
          try {
            await session.storeObject<Map<String, DailyLogRecord>>(
              dailyLogStorageKey,
              updatedLogs,
              (map) => {
                for (final entry in map.entries)
                  entry.key: entry.value.toJson(),
              },
            );
          } catch (e) {
            // Keep the notification visible and show nothing on write failure.
            AppLogger.logError(
              'Failed to persist Done action from notification: $e',
              tag: 'NotificationAction',
            );
            return;
          }
        }

        await dismissNotificationAndPreserveWeekly(
          plugin: plugin,
          notificationId: notificationId,
          slot: slot,
          settings: reminderSettings,
          plan: plan,
        );
        break;

      case RoutineNotificationAction.snooze:
        final shouldSnooze = RoutineNotificationActions.shouldScheduleSnooze(
          settings: reminderSettings,
          logs: logs,
          now: now,
          slot: slot,
          dayRoutine: dayRoutine,
        );
        final snoozeId = RoutineNotificationActions.snoozeNotificationId(slot);
        if (!shouldSnooze) {
          await _safeCancel(plugin, snoozeId);
          return;
        }

        final message = ReminderMessageBuilder.build(
          dayRoutine: dayRoutine,
          isMorning: slot == WidgetSlot.morning,
        );
        if (message == null) return;

        await LocalNotificationService.ensureLocalTimezone();
        final fireTime = tz.TZDateTime.from(
          RoutineNotificationActions.snoozeFireTime(now),
          tz.local,
        );
        await LocalNotificationService.scheduleRoutineSnoozeWithPlugin(
          plugin: plugin,
          slot: slot,
          title: message.title,
          body: message.body,
          scheduledDate: fireTime,
        );
        break;
    }
  } finally {
    await Hive.close();
  }
}

/// Dismisses [notificationId] and cancels any pending snooze for [slot].
///
/// Because `flutter_local_notifications`'s Android `cancel(id)` removes both
/// the shade notification and any repeating alarm with the same ID, cancelling
/// one of the 14 weekly IDs (`2147483002..2147483015`) immediately re-schedules
/// that single weekly alarm for next week so the weekly schedule stays intact.
Future<void> dismissNotificationAndPreserveWeekly({
  required FlutterLocalNotificationsPlugin plugin,
  required int? notificationId,
  required WidgetSlot slot,
  required ReminderSettings settings,
  required RoutinePlan plan,
}) async {
  final snoozeId = RoutineNotificationActions.snoozeNotificationId(slot);
  await _safeCancel(plugin, snoozeId);

  if (notificationId == null || notificationId == snoozeId) return;

  await _safeCancel(plugin, notificationId);

  final weekly =
      RoutineNotificationActions.parseWeeklyReminderId(notificationId);
  if (weekly == null) return;

  final isMorning = weekly.slot == WidgetSlot.morning;
  final isEnabled = isMorning ? settings.morningEnabled : settings.nightEnabled;
  if (!isEnabled) return;

  final dayRoutine = plan.days[weekly.weekday];
  if (dayRoutine == null) return;
  final message = ReminderMessageBuilder.build(
    dayRoutine: dayRoutine,
    isMorning: isMorning,
  );
  if (message == null) return;

  await LocalNotificationService.ensureLocalTimezone();
  final tzNow = tz.TZDateTime.now(tz.local);
  // Advance the reference by 1 minute so a sub-second early alarm delivery
  // never re-schedules into the same day's already-fired slot.
  final afterFired = tzNow.add(const Duration(minutes: 1));
  final time = isMorning ? settings.morningTime : settings.nightTime;
  final notBeforeDate = settings.isPausedOn(tzNow) ? settings.pausedUntil : null;

  final normalDate = RoutineReminderService.nextInstanceOfWeekdayAndTime(
    weekday: weekly.weekday,
    hour: time.hour,
    minute: time.minute,
    now: afterFired,
  );
  final scheduledDate = RoutineReminderService.nextInstanceOfWeekdayAndTime(
    weekday: weekly.weekday,
    hour: time.hour,
    minute: time.minute,
    now: afterFired,
    notBeforeDate: notBeforeDate,
  );

  final scheduleMode =
      await LocalNotificationService.resolveAndroidScheduleMode(plugin);
  await LocalNotificationService.scheduleWeeklyRoutineReminderWithPlugin(
    plugin: plugin,
    id: notificationId,
    title: message.title,
    body: message.body,
    scheduledDate: scheduledDate,
    scheduleMode: scheduleMode,
    payload: RoutineNotificationActions.payloadForSlot(weekly.slot),
    repeatWeekly: true,
    delayFirstFire: scheduledDate != normalDate,
  );
}

Future<void> _safeCancel(
  FlutterLocalNotificationsPlugin plugin,
  int id,
) async {
  try {
    await plugin.cancel(id);
  } catch (e) {
    AppLogger.logWarning(
      'Error cancelling notification $id: $e',
      tag: 'NotificationAction',
    );
  }
}

List<SkinCareProduct> _readProducts(SessionManager session) {
  try {
    return session.getObjectList<SkinCareProduct>(
          productsStorageKey,
          SkinCareProduct.fromJson,
        ) ??
        const <SkinCareProduct>[];
  } catch (_) {
    return const <SkinCareProduct>[];
  }
}

RoutineConfig _readRoutineConfig(SessionManager session) {
  final raw = session.getRaw(routineConfigStorageKey);
  return raw is String
      ? RoutineConfig.fromStorageJsonString(raw)
      : RoutineConfig.defaults;
}

Map<String, DailyLogRecord> _readLogs(SessionManager session) {
  try {
    return session.getCachedObject<Map<String, DailyLogRecord>>(
          dailyLogStorageKey,
          DailyLogNotifier.parseLogsMap,
        ) ??
        const <String, DailyLogRecord>{};
  } catch (_) {
    return const <String, DailyLogRecord>{};
  }
}

ReminderSettings _readReminderSettings(SessionManager session) {
  try {
    return session.getCachedObject<ReminderSettings>(
          reminderSettingsStorageKey,
          ReminderSettings.fromJson,
        ) ??
        const ReminderSettings();
  } catch (_) {
    return const ReminderSettings();
  }
}
