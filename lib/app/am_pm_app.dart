import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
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
  }

  void _handleNotificationPayload(String payload) {
    final targetTab = LocalNotificationService.targetTabForPayload(payload);
    if (targetTab == null) return;
    ref.read(navNotifier.notifier).setNavBarIndex(targetTab);
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  @override
  void dispose() {
    _notificationSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    ref.watch(reminderSchedulerProvider);

    return MaterialApp(
      title: 'AM/PM',
      debugShowCheckedModeBanner: false,
      onGenerateRoute: RouteGenerator.generateRoute,
      navigatorKey: navigatorKey,
      themeMode: themeMode,
      theme: AmPmTheme.lightTheme,
      darkTheme: AmPmTheme.darkTheme,
      initialRoute: NavBarView.route,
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
