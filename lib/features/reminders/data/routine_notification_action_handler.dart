import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/data/routine_reminder_service.dart';
import 'package:am_pm/features/reminders/domain/notification_action_coordinator.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/irritation_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/routine_config_notifier.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/widget/data/home_widget_service.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

/// Port name registered by the live UI isolate so notification and widget
/// background isolates hand off actions to the UI isolate whenever it is alive
/// in the same process.
///
/// WHY: POSIX file locks (`flock`/`fcntl`) on Android/Linux are per-process,
/// not per-isolate. Two `Hive` instances open simultaneously inside one OS
/// process do not lock each other and can corrupt or overwrite box frames.
/// Therefore a background isolate MUST NEVER open Hive while the UI isolate
/// holds Hive open in the same process.
const String notificationActionSyncPortName = 'am_pm_notification_action_sync';

final NotificationActionCoordinator _backgroundCoordinator =
    NotificationActionCoordinator();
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

  final request = _backgroundCoordinator.createRequest(
    action: action,
    slot: slot,
    notificationId: response.id,
  );

  await _backgroundCoordinator.dispatchFromBackground(
    request: request,
    trySendToUi: (req) => _trySendNotificationActionToLiveUi(req),
    onHeadlessFallback: _handleActionHeadless,
  );
}

Future<bool>? _trySendNotificationActionToLiveUi(
  NotificationActionRequest request,
) {
  final livePort = IsolateNameServer.lookupPortByName(
    notificationActionSyncPortName,
  );
  if (livePort == null) return null;

  final replyPort = ReceivePort();
  final completer = Completer<bool>();
  late final StreamSubscription<dynamic> sub;
  sub = replyPort.listen(
    (message) {
      if (!completer.isCompleted) {
        completer.complete(message == true);
      }
      sub.cancel();
      replyPort.close();
    },
    onError: (_) {
      if (!completer.isCompleted) completer.complete(false);
      sub.cancel();
      replyPort.close();
    },
    onDone: () {
      if (!completer.isCompleted) completer.complete(false);
    },
  );

  try {
    livePort.send(<String, Object?>{
      'kind': 'notification',
      'actionId': request.actionId,
      'action': request.action.name,
      'slot': request.slot.name,
      'notificationId': request.notificationId,
      'sentAtMs': request.sentAtMs,
      'replyPort': replyPort.sendPort,
    });
  } catch (e) {
    AppLogger.logWarning(
      'Live UI isolate send failed ($e); falling back to headless Hive',
      tag: 'NotificationAction',
    );
    sub.cancel();
    replyPort.close();
    return null;
  }

  return completer.future.whenComplete(() {
    sub.cancel();
    replyPort.close();
  });
}

Future<void> _handleActionHeadless(NotificationActionRequest request) async {
  // Never open Hive from this headless isolate if a live UI isolate holds it
  // open in the same process (per-process POSIX file locking).
  WidgetsFlutterBinding.ensureInitialized();

  if (!_backgroundHiveInitialized) {
    await Hive.initFlutter();
    _backgroundHiveInitialized = true;
  }
  if (Hive.isBoxOpen(localCacheBox)) {
    await Hive.box(localCacheBox).close();
  }
  await Hive.openBox(localCacheBox);

  final now = DateTime.now();
  late final List<SkinCareProduct> products;
  late final RoutinePlan plan;
  late final DayRoutine dayRoutine;
  late final Map<String, DaySlotOverrides> overrides;
  late final DaySlotOverrides? todayOverride;
  late final IrritationMode? irritationMode;
  late Map<String, DailyLogRecord> logs;
  late final ReminderSettings reminderSettings;
  late final String themeMode;
  var persistFailed = false;

  try {
    final session = SessionManager();
    products = _readProducts(session);
    final routineConfig = _readRoutineConfig(session);
    plan = RoutinePlanner.generate(
      products,
      today: now,
      config: routineConfig,
    );
    overrides = DayOverrideCodec.tryFromStorageJsonString(
          session.getRaw(dayOverridesStorageKey),
        ) ??
        const <String, DaySlotOverrides>{};
    todayOverride = overrides[StreakCalculator.dateKey(now)];
    irritationMode = _readIrritationMode(session, now);
    dayRoutine = IrritationModeResolver.resolveEffectiveDay(
      plan: plan,
      products: products,
      date: now,
      mode: irritationMode,
      dayOverride: todayOverride,
      config: routineConfig,
    );
    logs = _readLogs(session);
    reminderSettings = _readReminderSettings(session);
    themeMode = readStoredThemeModeName(session);

    if (request.action == RoutineNotificationAction.done) {
      final alreadyDone = RoutineNotificationActions.isSlotDone(
        logs: logs,
        date: now,
        slot: request.slot,
        dayRoutine: dayRoutine,
      );
      if (!alreadyDone) {
        final updatedLogs = WidgetSummaryBuilder.markSlotDone(
          logs: logs,
          date: now,
          slot: request.slot,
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
            logs = updatedLogs;
          } catch (e) {
            // Keep the notification visible and show nothing on write failure.
            AppLogger.logError(
              'Failed to persist Done action from notification: $e',
              tag: 'NotificationAction',
            );
            persistFailed = true;
          }
        }
      }
    }
  } finally {
    // Close Hive immediately after storage access so writes flush before
    // notification/widget IPC or a subsequent app launch.
    await Hive.close();
  }

  if (persistFailed) return;

  final plugin = FlutterLocalNotificationsPlugin();
  switch (request.action) {
    case RoutineNotificationAction.done:
      await dismissNotificationAndPreserveWeekly(
        plugin: plugin,
        notificationId: request.notificationId,
        slot: request.slot,
        settings: reminderSettings,
        plan: plan,
        irritationMode: irritationMode,
      );
      final excusedDates = reminderSettings.pausedDates.union(
        DayOverrideCodec.fullySkippedDates(overrides),
      );
      final snapshot = WidgetSummaryBuilder.buildDaySnapshot(
        plan: plan,
        logs: logs,
        pausedDates: excusedDates,
        themeMode: themeMode,
        now: now,
        effectiveDayRoutine: dayRoutine,
        morningSkipped: todayOverride?.isMorningSkipped == true,
        nightSkipped: todayOverride?.isNightSkipped == true,
        products: products,
      );
      // Uses AmPmWidgetBridgePlugin registered on this headless FlutterEngine.
      await HomeWidgetService.instance.pushSnapshot(snapshot);
      break;

    case RoutineNotificationAction.snooze:
      final shouldSnooze = RoutineNotificationActions.shouldScheduleSnooze(
        settings: reminderSettings,
        logs: logs,
        now: now,
        slot: request.slot,
        dayRoutine: dayRoutine,
      );
      final snoozeId =
          RoutineNotificationActions.snoozeNotificationId(request.slot);
      if (!shouldSnooze) {
        await _safeCancel(plugin, snoozeId);
        return;
      }

      final message = ReminderMessageBuilder.build(
        dayRoutine: dayRoutine,
        isMorning: request.slot == WidgetSlot.morning,
      );
      if (message == null) return;

      await LocalNotificationService.ensureLocalTimezone();
      final fireTime = tz.TZDateTime.from(
        RoutineNotificationActions.snoozeFireTime(now),
        tz.local,
      );
      await LocalNotificationService.scheduleRoutineSnoozeWithPlugin(
        plugin: plugin,
        slot: request.slot,
        title: message.title,
        body: message.body,
        scheduledDate: fireTime,
      );
      break;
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
  IrritationMode? irritationMode,
}) async {
  final snoozeId = RoutineNotificationActions.snoozeNotificationId(slot);
  final overrideOneShotId =
      RoutineNotificationActions.overrideOneShotNotificationId(slot);
  final followUpId = RoutineNotificationActions.followUpNotificationId(slot);
  final todayModeOneShotId =
      RoutineNotificationActions.irritationOneShotNotificationId(
    dayIndex: 0,
    slot: slot,
  );
  await _safeCancel(plugin, snoozeId);
  await _safeCancel(plugin, overrideOneShotId);
  await _safeCancel(plugin, followUpId);
  await _safeCancel(plugin, todayModeOneShotId);

  if (notificationId == null ||
      notificationId == snoozeId ||
      notificationId == overrideOneShotId ||
      notificationId == todayModeOneShotId ||
      RoutineNotificationActions.isIrritationOneShotId(notificationId)) {
    if (notificationId != null) {
      await _safeCancel(plugin, notificationId);
    }
    return;
  }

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
  final slotPlan = RoutineNotificationActions.planWeekdaySlotSchedule(
    weekday: weekly.weekday,
    slot: weekly.slot,
    slotEnabled: isEnabled,
    time: time,
    now: afterFired,
    pausedUntil: settings.isPausedOn(tzNow) ? settings.pausedUntil : null,
    plan: plan,
    irritationMode: irritationMode,
  );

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
    notBeforeDate: slotPlan.weeklyNotBeforeDate,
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

IrritationMode? _readIrritationMode(SessionManager session, DateTime now) {
  final parsed = IrritationMode.tryFromStorageJsonString(
    session.getRaw(irritationModeStorageKey),
  );
  if (parsed == null || parsed.isExpiredOn(now)) return null;
  return parsed;
}
