import 'dart:async';
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;

final notificationServiceProvider = Provider<LocalNotificationService>(
  (ref) => Setup.notificationService,
);

class LocalNotificationService {
  static const String _fallbackTimezone = 'Asia/Kuala_Lumpur';

  static const String payloadRoutineMorning = 'routine:morning';
  static const String payloadRoutineNight = 'routine:night';
  static const String payloadProductExpiry = 'product:expiry';

  /// Maps a notification payload to a bottom-nav tab index:
  /// 0 = Today, 2 = Shelf.
  static int? targetTabForPayload(String? payload) {
    if (payload == null || payload.isEmpty) return null;
    if (payload.startsWith('routine:')) return 0;
    if (payload.startsWith('product:')) return 2;
    return null;
  }

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  final StreamController<String> _payloadController =
      StreamController<String>.broadcast();

  bool _initialized = false;
  String? _resolvedTimezoneName;
  String? _pendingLaunchPayload;

  String get resolvedTimezoneName => _resolvedTimezoneName ?? tz.local.name;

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
    if (_payloadController.hasListener) {
      _payloadController.add(payload);
    } else {
      _pendingLaunchPayload = payload;
    }
  }

  Future<void> initializeNotifications() async {
    if (_initialized) return;

    tz.initializeTimeZones();
    try {
      final timezoneInfo = await FlutterTimezone.getLocalTimezone();
      final timezoneName = timezoneInfo.identifier;
      tz.setLocalLocation(tz.getLocation(timezoneName));
      _resolvedTimezoneName = timezoneName;
      AppLogger.log(
        'Resolved device timezone: $timezoneName',
        tag: 'NotificationService',
      );
      debugPrint('[NotificationService] Resolved timezone: $timezoneName');
    } catch (e) {
      tz.setLocalLocation(tz.getLocation(_fallbackTimezone));
      _resolvedTimezoneName = _fallbackTimezone;
      AppLogger.logWarning(
        'Failed to resolve device timezone ($e); falling back to $_fallbackTimezone',
        tag: 'NotificationService',
      );
      debugPrint(
        '[NotificationService] Failed to resolve device timezone ($e); falling back to $_fallbackTimezone',
      );
    }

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
        final granted = await android.requestNotificationsPermission();
        if (granted != null) return granted;
        return await android.areNotificationsEnabled() ?? true;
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
  }) async {
    try {
      await flutterLocalNotificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'am_pm_reminders',
            'Routine reminders',
            channelDescription: 'Daily morning and night routine reminders',
            importance: Importance.high,
            priority: Priority.high,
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

  Future<void> scheduleReminderBefore({
    required int id,
    required String title,
    required String body,
    required DateTime targetDate,
    required Duration reminderPeriod,
    String payload = payloadProductExpiry,
  }) async {
    final notificationDate = targetDate.subtract(reminderPeriod);

    if (notificationDate.isBefore(DateTime.now())) {
      AppLogger.logWarning(
          'You are attempting to schedule notification in the past');
      return;
    }

    final tz.TZDateTime scheduledDate =
        tz.TZDateTime.from(notificationDate, tz.local);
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
