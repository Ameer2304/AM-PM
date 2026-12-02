import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/features.dart';

class AmPmApp extends ConsumerStatefulWidget {
  const AmPmApp({super.key});

  @override
  ConsumerState<AmPmApp> createState() => _AmPmAppState();
}

class _AmPmAppState extends ConsumerState<AmPmApp> {
  StreamSubscription<String>? _notificationSub;
  ReceivePort? _notificationActionPort;

  @override
  void initState() {
    super.initState();
    _notificationSub = Setup.notificationService.notificationPayloadStream
        .listen(_handleNotificationPayload);
    HomeWidgetService.instance.setLiveHandlers(
      onMarkSlotDone: _handleWidgetMarkSlotDone,
      onRefreshWidget: _handleWidgetRefresh,
    );
    _registerNotificationActionPort();
  }

  void _registerNotificationActionPort() {
    IsolateNameServer.removePortNameMapping(notificationActionSyncPortName);
    final port = ReceivePort();
    _notificationActionPort = port;
    IsolateNameServer.registerPortWithName(
      port.sendPort,
      notificationActionSyncPortName,
    );
    port.listen(_handleNotificationActionMessage);
  }

  Future<void> _handleNotificationActionMessage(dynamic raw) async {
    if (raw is! Map) return;
    final replyPort = raw['replyPort'] as SendPort?;
    final sentAtMs = raw['sentAtMs'] as int? ?? 0;
    final ageMs = DateTime.now().millisecondsSinceEpoch - sentAtMs;

    // If the background isolate already timed out and wrote Hive directly,
    // reload from disk instead of re-running the action.
    if (ageMs > notificationActionSyncTimeoutMs) {
      await ref.read(dailyLogProvider.notifier).reloadFromStorage();
      replyPort?.send(false);
      return;
    }

    final action = RoutineNotificationActions.parseActionId(
      raw['actionId'] as String?,
    );
    final slot = RoutineNotificationActions.slotFromPayload(
      raw['payload'] as String?,
    );
    final notificationId = raw['notificationId'] as int?;
    if (action == null || slot == null) {
      replyPort?.send(true);
      return;
    }

    try {
      final now = DateTime.now();
      final plan = RoutineEngine.generate(
        ref.read(skinCareProductProvider),
        today: now,
        config: ref.read(routineConfigProvider),
      );
      final dayRoutine = plan.forDate(now);
      final settings = ref.read(reminderSettingsProvider);

      switch (action) {
        case RoutineNotificationAction.done:
          final saved = await ref.read(dailyLogProvider.notifier).markSlotDone(
                date: now,
                slot: slot,
                dayRoutine: dayRoutine,
              );
          if (saved) {
            await dismissNotificationAndPreserveWeekly(
              plugin: Setup.notificationService.flutterLocalNotificationsPlugin,
              notificationId: notificationId,
              slot: slot,
              settings: settings,
              plan: plan,
            );
            await _pushWidgetSnapshot(now, plan);
          }
          break;

        case RoutineNotificationAction.snooze:
          final logs = ref.read(dailyLogProvider);
          final shouldSnooze = RoutineNotificationActions.shouldScheduleSnooze(
            settings: settings,
            logs: logs,
            now: now,
            slot: slot,
            dayRoutine: dayRoutine,
          );
          if (!shouldSnooze) {
            await Setup.notificationService.cancelNotificationById(
              RoutineNotificationActions.snoozeNotificationId(slot),
            );
            break;
          }
          final message = ReminderMessageBuilder.build(
            dayRoutine: dayRoutine,
            isMorning: slot == WidgetSlot.morning,
          );
          if (message != null) {
            final fireTime = tz.TZDateTime.from(
              RoutineNotificationActions.snoozeFireTime(now),
              tz.local,
            );
            await Setup.notificationService.scheduleRoutineSnooze(
              slot: slot,
              title: message.title,
              body: message.body,
              scheduledDate: fireTime,
            );
          }
          break;
      }
      replyPort?.send(true);
    } catch (e) {
      AppLogger.logError(
        'Error handling live notification action: $e',
        tag: 'AmPmApp',
      );
      replyPort?.send(true);
    }
  }

  Future<void> _handleWidgetMarkSlotDone(WidgetSlot? slotOverride) async {
    final now = DateTime.now();
    final slot = slotOverride ?? WidgetSummaryBuilder.slotForTime(now);
    // Compute directly from RoutineEngine so tapping Done never triggers reminder rescheduling.
    final plan = RoutineEngine.generate(
      ref.read(skinCareProductProvider),
      today: now,
      config: ref.read(routineConfigProvider),
    );
    await ref.read(dailyLogProvider.notifier).markSlotDone(
          date: now,
          slot: slot,
          dayRoutine: plan.forDate(now),
        );
    await _pushWidgetSnapshot(now, plan);
  }

  Future<void> _handleWidgetRefresh() async {
    final now = DateTime.now();
    final plan = RoutineEngine.generate(
      ref.read(skinCareProductProvider),
      today: now,
      config: ref.read(routineConfigProvider),
    );
    await _pushWidgetSnapshot(now, plan);
  }

  Future<void> _pushWidgetSnapshot(DateTime now, RoutinePlan plan) async {
    final snapshot = WidgetSummaryBuilder.buildDaySnapshot(
      plan: plan,
      logs: ref.read(dailyLogProvider),
      pausedDates: ref.read(reminderSettingsProvider).pausedDates,
      themeMode: ref.read(themeModeProvider).name,
      now: now,
    );
    await ref.read(homeWidgetServiceProvider).pushSnapshot(snapshot);
  }

  void _handleNotificationPayload(String payload) {
    final targetTab = LocalNotificationService.targetTabForPayload(payload);
    if (targetTab == null) return;
    ref.read(navNotifier.notifier).setNavBarIndex(targetTab);
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  @override
  void dispose() {
    IsolateNameServer.removePortNameMapping(notificationActionSyncPortName);
    _notificationActionPort?.close();
    _notificationActionPort = null;
    HomeWidgetService.instance.setLiveHandlers();
    _notificationSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    ref.watch(reminderSchedulerProvider);
    ref.watch(widgetSyncProvider);

    return MaterialApp(
      title: 'AM/PM',
      debugShowCheckedModeBanner: false,
      onGenerateRoute: RouteGenerator.generateRoute,
      navigatorKey: navigatorKey,
      themeMode: themeMode,
      theme: AmPmTheme.lightTheme,
      darkTheme: AmPmTheme.darkTheme,
      home: const NavBarView(),
      builder: (context, child) {
        final mediaQueryData = MediaQuery.of(context);
        final scale = mediaQueryData.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: .99,
        );
        final pixelRatio = mediaQueryData.devicePixelRatio.clamp(1.0, 4.0);
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: scale,
            devicePixelRatio: pixelRatio,
          ),
          child: Overlay(
            initialEntries: [
              OverlayEntry(builder: (context) => child!),
            ],
          ),
        );
      },
    );
  }
}
