import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/skin_diary_notifier.dart';
import 'package:am_pm/features/features.dart';

class AmPmApp extends ConsumerStatefulWidget {
  const AmPmApp({super.key});

  @override
  ConsumerState<AmPmApp> createState() => _AmPmAppState();
}

class _AmPmAppState extends ConsumerState<AmPmApp> {
  final NotificationActionCoordinator _actionCoordinator =
      NotificationActionCoordinator();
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_runPhotoStartupMaintenance());
    });
  }

  Future<void> _runPhotoStartupMaintenance() async {
    try {
      final photoStorage = ref.read(photoStorageServiceProvider);
      final products = ref.read(skinCareProductProvider);
      final diary = ref.read(skinDiaryProvider);

      final result = await photoStorage.migrateCachePhotos(
        productPhotoPaths: {
          for (final p in products)
            if (p.photoPath != null) p.id: p.photoPath,
        },
        diaryPhotoPaths: {
          for (final e in diary)
            if (e.photoPath != null) e.id: e.photoPath,
        },
        saveProducts: (updates) => ref
            .read(skinCareProductProvider.notifier)
            .applyPhotoMigration(updates),
        saveDiaryEntries: (updates) =>
            ref.read(skinDiaryProvider.notifier).applyPhotoMigration(updates),
      );

      if (result.succeeded && mounted) {
        final currentProducts = ref.read(skinCareProductProvider);
        final currentDiary = ref.read(skinDiaryProvider);
        await photoStorage.cleanupOrphanPhotos(
          referencedPaths: [
            for (final p in currentProducts) p.photoPath,
            for (final e in currentDiary) e.photoPath,
          ],
        );
      }
    } catch (e) {
      AppLogger.logWarning(
        'Photo startup maintenance failed: $e',
        tag: 'AmPmApp',
      );
    }
  }

  void _registerNotificationActionPort() {
    IsolateNameServer.removePortNameMapping(notificationActionSyncPortName);
    final port = ReceivePort();
    _notificationActionPort = port;
    IsolateNameServer.registerPortWithName(
      port.sendPort,
      notificationActionSyncPortName,
    );
    port.listen(_handleBackgroundPortMessage);
  }

  void _handleBackgroundPortMessage(dynamic raw) {
    if (raw is! Map) return;
    final replyPort = raw['replyPort'] as SendPort?;
    final kind = raw['kind'] as String? ?? 'notification';

    if (kind == 'widget_refresh') {
      // Ack synchronously before queueing work so the background isolate never
      // opens a second Hive instance in the same process.
      replyPort?.send(true);
      _handleWidgetRefresh();
      return;
    }

    if (kind == 'widget_mark_done') {
      replyPort?.send(true);
      final actionId = raw['actionId'] as String?;
      if (actionId != null && !_actionCoordinator.rememberActionId(actionId)) {
        return;
      }
      final slot = WidgetSlot.fromKey(raw['slot'] as String?);
      _handleWidgetMarkSlotDone(slot);
      return;
    }

    final actionName = raw['action'] as String?;
    final action = actionName == RoutineNotificationAction.done.name
        ? RoutineNotificationAction.done
        : actionName == RoutineNotificationAction.snooze.name
            ? RoutineNotificationAction.snooze
            : RoutineNotificationActions.parseActionId(
                raw['actionId'] as String?,
              );
    final slot = WidgetSlot.fromKey(raw['slot'] as String?) ??
        RoutineNotificationActions.slotFromPayload(raw['payload'] as String?);
    final notificationId = raw['notificationId'] as int?;
    final sentAtMs = raw['sentAtMs'] as int? ?? 0;

    if (action == null || slot == null) {
      replyPort?.send(true);
      return;
    }

    final request = NotificationActionRequest(
      actionId: raw['actionId'] as String? ?? '${slot.name}:$sentAtMs',
      action: action,
      slot: slot,
      notificationId: notificationId,
      sentAtMs: sentAtMs,
    );

    unawaited(
      _actionCoordinator
          .receiveOnUi(
        request: request,
        sendAck: () => replyPort?.send(true),
        isSlotDone: _isSlotDoneToday,
        onUiHandle: _executeNotificationActionOnUi,
        onAlreadyDone: _dismissAlreadyDoneNotificationOnUi,
      )
          .catchError((Object e) {
        AppLogger.logError(
          'Error handling live notification action: $e',
          tag: 'AmPmApp',
        );
        return NotificationUiOutcome.processed;
      }),
    );
  }

  ({
    RoutinePlan plan,
    DayRoutine effectiveRoutine,
    DaySlotOverrides? todayOverride,
    IrritationMode? irritationMode,
    Set<String> fullySkippedDates,
  }) _resolveTodayState(DateTime now) {
    final products = ref.read(skinCareProductProvider);
    final config = ref.read(routineConfigProvider);
    final plan = RoutinePlanner.generate(
      products,
      today: now,
      config: config,
    );
    final overrides = ref.read(dayOverridesProvider);
    final todayOverride = overrides[StreakCalculator.dateKey(now)];
    final irritationMode = ref.read(irritationModeProvider);
    final effectiveRoutine = IrritationModeResolver.resolveEffectiveDay(
      plan: plan,
      products: products,
      date: now,
      mode: irritationMode,
      dayOverride: todayOverride,
      config: config,
    );
    return (
      plan: plan,
      effectiveRoutine: effectiveRoutine,
      todayOverride: todayOverride,
      irritationMode: irritationMode,
      fullySkippedDates: DayOverrideCodec.fullySkippedDates(overrides),
    );
  }

  bool _isSlotDoneToday(WidgetSlot slot) {
    final now = DateTime.now();
    final resolved = _resolveTodayState(now);
    return RoutineNotificationActions.isSlotDone(
      logs: ref.read(dailyLogProvider),
      date: now,
      slot: slot,
      dayRoutine: resolved.effectiveRoutine,
    );
  }

  Future<void> _dismissAlreadyDoneNotificationOnUi(
    NotificationActionRequest request,
  ) async {
    final now = DateTime.now();
    final resolved = _resolveTodayState(now);
    await dismissNotificationAndPreserveWeekly(
      plugin: Setup.notificationService.flutterLocalNotificationsPlugin,
      notificationId: request.notificationId,
      slot: request.slot,
      settings: ref.read(reminderSettingsProvider),
      plan: resolved.plan,
      irritationMode: resolved.irritationMode,
    );
  }

  Future<void> _executeNotificationActionOnUi(
    NotificationActionRequest request,
  ) async {
    final now = DateTime.now();
    final resolved = _resolveTodayState(now);
    final dayRoutine = resolved.effectiveRoutine;
    final settings = ref.read(reminderSettingsProvider);

    switch (request.action) {
      case RoutineNotificationAction.done:
        final saved = await ref.read(dailyLogProvider.notifier).markSlotDone(
              date: now,
              slot: request.slot,
              dayRoutine: dayRoutine,
            );
        if (saved) {
          await dismissNotificationAndPreserveWeekly(
            plugin: Setup.notificationService.flutterLocalNotificationsPlugin,
            notificationId: request.notificationId,
            slot: request.slot,
            settings: settings,
            plan: resolved.plan,
            irritationMode: resolved.irritationMode,
          );
          await _pushWidgetSnapshot(now, resolved);
        }
        break;

      case RoutineNotificationAction.snooze:
        final logs = ref.read(dailyLogProvider);
        final shouldSnooze = RoutineNotificationActions.shouldScheduleSnooze(
          settings: settings,
          logs: logs,
          now: now,
          slot: request.slot,
          dayRoutine: dayRoutine,
        );
        if (!shouldSnooze) {
          await Setup.notificationService.cancelNotificationById(
            RoutineNotificationActions.snoozeNotificationId(request.slot),
          );
          break;
        }
        final message = ReminderMessageBuilder.build(
          dayRoutine: dayRoutine,
          isMorning: request.slot == WidgetSlot.morning,
        );
        if (message != null) {
          final fireTime = tz.TZDateTime.from(
            RoutineNotificationActions.snoozeFireTime(now),
            tz.local,
          );
          await Setup.notificationService.scheduleRoutineSnooze(
            slot: request.slot,
            title: message.title,
            body: message.body,
            scheduledDate: fireTime,
          );
        }
        break;
    }
  }

  Future<void> _handleWidgetMarkSlotDone(WidgetSlot? slotOverride) {
    return _actionCoordinator.enqueueUiWork(() async {
      final now = DateTime.now();
      final slot = slotOverride ?? WidgetSummaryBuilder.slotForTime(now);
      // Compute directly from RoutineEngine so tapping Done never triggers reminder rescheduling.
      final resolved = _resolveTodayState(now);
      await ref.read(dailyLogProvider.notifier).markSlotDone(
            date: now,
            slot: slot,
            dayRoutine: resolved.effectiveRoutine,
          );
      await _pushWidgetSnapshot(now, resolved);
    });
  }

  Future<void> _handleWidgetRefresh() {
    return _actionCoordinator.enqueueUiWork(() async {
      final now = DateTime.now();
      final resolved = _resolveTodayState(now);
      await _pushWidgetSnapshot(now, resolved);
    });
  }

  Future<void> _pushWidgetSnapshot(
    DateTime now,
    ({
      RoutinePlan plan,
      DayRoutine effectiveRoutine,
      DaySlotOverrides? todayOverride,
      IrritationMode? irritationMode,
      Set<String> fullySkippedDates,
    }) resolved,
  ) async {
    final excusedDates = ref
        .read(reminderSettingsProvider)
        .pausedDates
        .union(resolved.fullySkippedDates);
    final snapshot = WidgetSummaryBuilder.buildDaySnapshot(
      plan: resolved.plan,
      logs: ref.read(dailyLogProvider),
      pausedDates: excusedDates,
      themeMode: ref.read(themeModeProvider).name,
      now: now,
      effectiveDayRoutine: resolved.effectiveRoutine,
      morningSkipped: resolved.todayOverride?.isMorningSkipped == true,
      nightSkipped: resolved.todayOverride?.isNightSkipped == true,
      products: ref.read(skinCareProductProvider),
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
    final themeOptions = ref.watch(themeOptionsProvider);
    ref.watch(reminderSchedulerProvider);
    ref.watch(widgetSyncProvider);

    return MaterialApp(
      title: 'AM/PM',
      debugShowCheckedModeBanner: false,
      onGenerateRoute: RouteGenerator.generateRoute,
      navigatorKey: navigatorKey,
      themeMode: themeMode,
      theme: AmPmTheme.buildLightTheme(accent: themeOptions.accent),
      darkTheme: AmPmTheme.buildDarkTheme(
        accent: themeOptions.accent,
        amoled: themeOptions.amoledDark,
      ),
      home: const NavBarView(),
      builder: (context, child) {
        final mediaQueryData = MediaQuery.of(context);
        final pixelRatio = mediaQueryData.devicePixelRatio.clamp(1.0, 4.0);
        return MediaQuery(
          data: mediaQueryData.copyWith(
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
