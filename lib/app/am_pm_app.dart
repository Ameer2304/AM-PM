import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/features.dart';

class AmPmApp extends ConsumerWidget {
  const AmPmApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
      initialRoute: SplashView.route,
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
