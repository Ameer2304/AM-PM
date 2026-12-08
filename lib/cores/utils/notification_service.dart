import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;

final notificationServiceProvider = Provider<LocalNotificationService>(
  (ref) => Setup.notificationService,
);

class LocalNotificationService {
  static const String _fallbackTimezone = 'Asia/Kuala_Lumpur';
  static const int expiryReminderHour = 9;
  static const MethodChannel _androidNotificationsChannel =
      MethodChannel('dexterous.com/flutter/local_notifications');

  static const String routineReminderChannelId = 'am_pm_reminders';
  static const String routineReminderChannelName = 'Routine reminders';
  static const String routineReminderChannelDescription =
      'Daily morning and night routine reminders';

  static const String payloadRoutineMorning =
      RoutineNotificationActions.payloadRoutineMorning;
  static const String payloadRoutineNight =
      RoutineNotificationActions.payloadRoutineNight;
  static const String payloadProductExpiry = 'product:expiry';

  /// Action buttons attached to Morning and Night routine reminder
  /// notifications (and their one-shot snoozes). Expiry reminders have none.
  ///
  /// `Done` uses `cancelNotification: false` so the notification stays visible
  /// if the Hive write fails; the handler dismisses it after a successful save.
  static const List<AndroidNotificationAction> routineReminderActions = [
    AndroidNotificationAction(
      RoutineNotificationActions.doneActionId,
      RoutineNotificationActions.doneActionLabel,
      showsUserInterface: false,
      cancelNotification: false,
    ),
    AndroidNotificationAction(
      RoutineNotificationActions.snoozeActionId,
      RoutineNotificationActions.snoozeActionLabel,
      showsUserInterface: false,
      cancelNotification: true,
    ),
  ];

  static bool _timezoneInitialized = false;

  /// Initializes the timezone database and sets [tz.local] to the device's
  /// current timezone (falling back to [_fallbackTimezone]). Safe to call from
  /// both the UI isolate and headless background isolates.
  static Future<String> ensureLocalTimezone() async {
    if (!_timezoneInitialized) {
      tz.initializeTimeZones();
      _timezoneInitialized = true;
    }
    try {
      final timezoneInfo = await FlutterTimezone.getLocalTimezone();
      final timezoneName = timezoneInfo.identifier;
      tz.setLocalLocation(tz.getLocation(timezoneName));
      AppLogger.log(
        'Resolved device timezone: $timezoneName',
        tag: 'NotificationService',
      );
      debugPrint('[NotificationService] Resolved timezone: $timezoneName');
      return timezoneName;
    } catch (e) {
      tz.setLocalLocation(tz.getLocation(_fallbackTimezone));
      AppLogger.logWarning(
        'Failed to resolve device timezone ($e); falling back to $_fallbackTimezone',
        tag: 'NotificationService',
      );
      debugPrint(
        '[NotificationService] Failed to resolve device timezone ($e); falling back to $_fallbackTimezone',
      );
      return _fallbackTimezone;
    }
  }

  /// Resolves exact vs inexact Android alarm mode for [plugin].
  static Future<AndroidScheduleMode> resolveAndroidScheduleMode(
    FlutterLocalNotificationsPlugin plugin,
  ) async {
    try {
      if (!Platform.isAndroid) {
        return AndroidScheduleMode.exactAllowWhileIdle;
      }
      final android = plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final canExact = await android?.canScheduleExactNotifications() ?? false;
      return canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
    } catch (_) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
  }

  /// Maps a notification payload to a bottom-nav tab index:
  /// 0 = Today, 2 = Shelf.
  static int? targetTabForPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    if (payload.startsWith('routine:')) return 0;
    if (payload.startsWith('product:')) return 2;
    return null;
  }

  /// Computes the local fire time (09:00 on the reminder day) for a product
  /// expiry reminder, or `null` if that moment is not strictly after [now].
  static DateTime? computeExpiryFireTime({
    required DateTime targetDate,
    required Duration reminderPeriod,
    required DateTime now,
  }) {
    final fireTime = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day - reminderPeriod.inDays,
      expiryReminderHour,
      0,
    );
    if (!fireTime.isAfter(now)) return null;
    return fireTime;
  }

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  final StreamController<String> _payloadController =
      StreamController<String>.broadcast();

  bool _initialized = false;
  String? _pendingLaunchPayload;

  Stream<String> get notificationPayloadStream => _payloadController.stream;

  String? consumePendingPayload() {
    final payload = _pendingLaunchPayload;
    _pendingLaunchPayload = null;
    return payload;
  }

  LocalNotificationService();

  void _onNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    dispatchPayload(payload);
  }

  /// Dispatches a navigation payload (from a notification or home screen
  /// widget tap) to the active listener, or buffers it for cold start.
  void dispatchPayload(String payload) {
    if (payload.isEmpty) return;
    if (_payloadController.hasListener) {
      _payloadController.add(payload);
    } else {
      _pendingLaunchPayload = payload;
    }
  }

  Future<void> initializeNotifications({
    DidReceiveBackgroundNotificationResponseCallback?
        onBackgroundNotificationResponse,
  }) async {
    if (_initialized) return;

    await ensureLocalTimezone();

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@drawable/ic_launcher_monochrome');
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings();
    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );
    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
      onDidReceiveBackgroundNotificationResponse:
          onBackgroundNotificationResponse,
    );

    try {
      final launchDetails = await flutterLocalNotificationsPlugin
          .getNotificationAppLaunchDetails();
      if (launchDetails != null && launchDetails.didNotificationLaunchApp) {
        final payload = launchDetails.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          _pendingLaunchPayload = payload;
        }
      }
    } catch (e) {
      AppLogger.logWarning(
        'Error reading notification launch details: $e',
        tag: 'NotificationService',
      );
    }

    _initialized = true;
  }

  Future<bool> canScheduleExactAlarms() async {
    try {
      if (!Platform.isAndroid) return true;
      final android = flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return false;
      return await android.canScheduleExactNotifications() ?? false;
    } catch (e) {
      AppLogger.logWarning(
        'Error checking exact alarm permission: $e',
        tag: 'NotificationService',
      );
      return false;
    }
  }

  Future<bool> requestNotificationPermission() async {
    try {
      if (Platform.isAndroid) {
        final android = flutterLocalNotificationsPlugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        if (android == null) return false;
        if (await android.areNotificationsEnabled() == true) return true;
        final granted = await android.requestNotificationsPermission();
        if (granted != null) return granted;
        return await android.areNotificationsEnabled() ?? false;
      }
      return true;
    } catch (e) {
      AppLogger.logWarning(
        'Error requesting notification permission: $e',
        tag: 'NotificationService',
      );
      return false;
    }
  }

  Future<void> scheduleWeeklyRoutineReminder({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required AndroidScheduleMode scheduleMode,
    String payload = payloadRoutineMorning,
    bool repeatWeekly = true,
    bool delayFirstFire = false,
  }) async {
    await scheduleWeeklyRoutineReminderWithPlugin(
      plugin: flutterLocalNotificationsPlugin,
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      scheduleMode: scheduleMode,
      payload: payload,
      repeatWeekly: repeatWeekly,
      delayFirstFire: delayFirstFire,
    );
  }

  /// Shared routine reminder scheduler usable from both the UI isolate and
  /// headless background isolates.
  static Future<void> scheduleWeeklyRoutineReminderWithPlugin({
    required FlutterLocalNotificationsPlugin plugin,
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required AndroidScheduleMode scheduleMode,
    String payload = payloadRoutineMorning,
    bool repeatWeekly = true,
    bool delayFirstFire = false,
  }) async {
    try {
      if (repeatWeekly && delayFirstFire && Platform.isAndroid) {
        await _scheduleDelayedWeeklyAndroid(
          id: id,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          scheduleMode: scheduleMode,
          payload: payload,
        );
        return;
      }

      await plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            routineReminderChannelId,
            routineReminderChannelName,
            channelDescription: routineReminderChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
            actions: routineReminderActions,
          ),
        ),
        payload: payload,
        androidScheduleMode: scheduleMode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents:
            repeatWeekly ? DateTimeComponents.dayOfWeekAndTime : null,
      );
    } catch (e) {
      AppLogger.logError(
        'Error scheduling weekly routine reminder $id: $e',
        tag: 'NotificationService',
      );
    }
  }

  /// Schedules a lightweight reminder on the routine channel without slot
  /// action buttons (used for midday sunscreen reapply and evening streak
  /// check-in prompts; tapping opens Today).
  Future<void> scheduleRoutinePrompt({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required AndroidScheduleMode scheduleMode,
    required String payload,
    bool repeatDaily = false,
  }) async {
    try {
      await flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            routineReminderChannelId,
            routineReminderChannelName,
            channelDescription: routineReminderChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: payload,
        androidScheduleMode: scheduleMode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents:
            repeatDaily ? DateTimeComponents.time : null,
      );
    } catch (e) {
      AppLogger.logError(
        'Error scheduling routine prompt $id: $e',
        tag: 'NotificationService',
      );
    }
  }

  /// Schedules ONE one-shot snooze reminder for [slot] using its dedicated
  /// snooze ID (`2147483100` morning / `2147483101` night), replacing any
  /// previous pending snooze for that slot.
  Future<void> scheduleRoutineSnooze({
    required WidgetSlot slot,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
  }) async {
    await scheduleRoutineSnoozeWithPlugin(
      plugin: flutterLocalNotificationsPlugin,
      slot: slot,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
    );
  }

  /// Shared one-shot snooze scheduler usable from both the UI isolate and
  /// headless background isolates.
  static Future<void> scheduleRoutineSnoozeWithPlugin({
    required FlutterLocalNotificationsPlugin plugin,
    required WidgetSlot slot,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
  }) async {
    final snoozeId = RoutineNotificationActions.snoozeNotificationId(slot);
    try {
      await plugin.cancel(snoozeId);
      final scheduleMode = await resolveAndroidScheduleMode(plugin);
      await plugin.zonedSchedule(
        snoozeId,
        title,
        body,
        scheduledDate,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            routineReminderChannelId,
            routineReminderChannelName,
            channelDescription: routineReminderChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
            actions: routineReminderActions,
          ),
        ),
        payload: RoutineNotificationActions.payloadForSlot(slot),
        androidScheduleMode: scheduleMode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    } catch (e) {
      AppLogger.logError(
        'Error scheduling snooze reminder $snoozeId: $e',
        tag: 'NotificationService',
      );
    }
  }

  // shortcut: uses flutter_local_notifications 17.x Android MethodChannel payload
  // for scheduledNotificationRepeatFrequency=Weekly because the Dart API omits it;
  // replace if upgrading the plugin.
  static Future<void> _scheduleDelayedWeeklyAndroid({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required AndroidScheduleMode scheduleMode,
    required String payload,
  }) async {
    String two(int v) => v.toString().padLeft(2, '0');
    final isoDateTime =
        '${scheduledDate.year.toString().padLeft(4, '0')}-'
        '${two(scheduledDate.month)}-${two(scheduledDate.day)}T'
        '${two(scheduledDate.hour)}:${two(scheduledDate.minute)}:'
        '${two(scheduledDate.second)}';

    final serializedActions = routineReminderActions
        .map(
          (a) => <String, Object?>{
            'id': a.id,
            'title': a.title,
            'titleColorAlpha': null,
            'titleColorRed': null,
            'titleColorGreen': null,
            'titleColorBlue': null,
            'contextual': a.contextual,
            'showsUserInterface': a.showsUserInterface,
            'allowGeneratedReplies': a.allowGeneratedReplies,
            'inputs': const <Map<String, Object?>>[],
            'cancelNotification': a.cancelNotification,
          },
        )
        .toList();

    await _androidNotificationsChannel.invokeMethod<void>(
      'zonedSchedule',
      <String, Object?>{
        'id': id,
        'title': title,
        'body': body,
        'payload': payload,
        'scheduledDateTime': isoDateTime,
        'timeZoneName': scheduledDate.location.name,
        // ScheduledNotificationRepeatFrequency.Weekly (index 1) keeps the exact
        // future first-fire date and repeats every +1 week without opening the app.
        'scheduledNotificationRepeatFrequency': 1,
        'platformSpecifics': <String, Object?>{
          'channelId': routineReminderChannelId,
          'channelName': routineReminderChannelName,
          'channelDescription': routineReminderChannelDescription,
          'channelShowBadge': true,
          'channelAction':
              AndroidNotificationChannelAction.createIfNotExists.index,
          'importance': Importance.high.value,
          'priority': Priority.high.value,
          'playSound': true,
          'enableVibration': true,
          'autoCancel': true,
          'ongoing': false,
          'silent': false,
          'onlyAlertOnce': false,
          'showWhen': true,
          'usesChronometer': false,
          'chronometerCountDown': false,
          'showProgress': false,
          'maxProgress': 0,
          'progress': 0,
          'indeterminate': false,
          'enableLights': false,
          'fullScreenIntent': false,
          'colorized': false,
          'setAsGroupSummary': false,
          'groupAlertBehavior': GroupAlertBehavior.all.index,
          'audioAttributesUsage': AudioAttributesUsage.notification.value,
          'actions': serializedActions,
          'style': 0,
          'styleInformation': <String, Object>{
            'htmlFormatContent': false,
            'htmlFormatTitle': false,
          },
          'scheduleMode': scheduleMode.name,
        },
      },
    );
  }

  Future<void> scheduleReminderBefore({
    required int id,
    required String title,
    required String body,
    required DateTime targetDate,
    required Duration reminderPeriod,
    String payload = payloadProductExpiry,
  }) async {
    final fireTime = computeExpiryFireTime(
      targetDate: targetDate,
      reminderPeriod: reminderPeriod,
      now: DateTime.now(),
    );

    if (fireTime == null) {
      AppLogger.logWarning(
          'You are attempting to schedule notification in the past');
      return;
    }

    final tz.TZDateTime scheduledDate = tz.TZDateTime(
      tz.local,
      fireTime.year,
      fireTime.month,
      fireTime.day,
      fireTime.hour,
      fireTime.minute,
    );
    final canExact = await canScheduleExactAlarms();
    final scheduleMode = canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    await flutterLocalNotificationsPlugin.zonedSchedule(
      id,
      title,
      body,
      scheduledDate,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'am_pm_expiry_reminder_channel',
          'AM/PM Expiry Reminders',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      payload: payload,
      androidScheduleMode: scheduleMode,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> scheduleOneWeekBefore({
    required int id,
    required String title,
    required String body,
    required DateTime targetDate,
  }) async {
    await scheduleReminderBefore(
      id: id,
      title: title,
      body: body,
      targetDate: targetDate,
      reminderPeriod: const Duration(days: 7),
    );
  }

  Future<void> scheduleTwoWeeksBefore({
    required int id,
    required String title,
    required String body,
    required DateTime targetDate,
  }) async {
    await scheduleReminderBefore(
      id: id,
      title: title,
      body: body,
      targetDate: targetDate,
      reminderPeriod: const Duration(days: 14),
    );
  }

  Future<void> scheduleOneMonthBefore({
    required int id,
    required String title,
    required String body,
    required DateTime targetDate,
  }) async {
    await scheduleReminderBefore(
      id: id,
      title: title,
      body: body,
      targetDate: targetDate,
      reminderPeriod: const Duration(days: 30),
    );
  }

  Future<void> cancelNotificationById(int id) async {
    try {
      await flutterLocalNotificationsPlugin.cancel(id);
      AppLogger.log('Cancelled notification with ID: $id',
          tag: 'NotificationService');
    } catch (e) {
      AppLogger.logError('Error cancelling notification with ID $id: $e',
          tag: 'NotificationService');
    }
  }
}
