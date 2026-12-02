import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  @override
  void initState() {
    super.initState();
    _notificationSub = Setup.notificationService.notificationPayloadStream
        .listen(_handleNotificationPayload);
    HomeWidgetService.instance.setLiveHandlers(
      onMarkSlotDone: _handleWidgetMarkSlotDone,
      onRefreshWidget: _handleWidgetRefresh,
    );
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
