import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';

const String themeStorageKey = 'am_pm_theme_mode';

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  final sessionManager = ref.watch(sessionManagerProvider);
  return ThemeModeNotifier(sessionManager);
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  final SessionManager _sessionManager;

  ThemeModeNotifier(this._sessionManager)
      : super(_loadInitialThemeMode(_sessionManager));

  static ThemeMode _loadInitialThemeMode(SessionManager sessionManager) {
    try {
      final raw = sessionManager.getRaw(themeStorageKey);
      if (raw is String) {
        for (final mode in ThemeMode.values) {
          if (mode.name == raw) return mode;
        }
      } else if (raw is bool) {
        return raw ? ThemeMode.dark : ThemeMode.light;
      }
    } catch (_) {
      return ThemeMode.system;
    }
    return ThemeMode.system;
  }

  Future<void> toggleTheme(ThemeMode mode) async {
    state = mode;
    await _sessionManager.storeBuiltInType(themeStorageKey, mode.name);
  }
}

class AmPmTheme {
  static ThemeData lightTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: Palette.primaryColor,
    scaffoldBackgroundColor: Palette.backgroundColor,
    colorScheme: const ColorScheme.light(
      primary: Palette.primaryColor,
      secondary: Palette.bg3,
      surface: Palette.white,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.backgroundColor,
      elevation: 0,
      titleTextStyle: TextStyle(
        color: Palette.white,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    textTheme: TextTheme(
      displayLarge: TextStyle(
        color: Palette.text2,
        fontSize: 24,
        fontWeight: FontWeight.bold,
      ),
      bodyLarge: TextStyle(
        color: Palette.black,
        fontSize: 14,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderSide: BorderSide(color: Palette.borderColor),
        borderRadius: BorderRadius.circular(8),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: Palette.borderColor),
        borderRadius: BorderRadius.circular(8),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: Palette.primaryColor),
        borderRadius: BorderRadius.circular(8),
      ),
    ),
    dividerColor: Palette.dividerColor,
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Palette.primaryColor,
        foregroundColor: Palette.white,
      ),
    ),
  );

  static ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    primaryColor: Palette.primaryColor,
    scaffoldBackgroundColor: Palette.grey,
    colorScheme: ColorScheme.dark(
      primary: Palette.primaryColor,
      secondary: Palette.bg3,
      surface: Palette.text2,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Palette.grey,
      elevation: 0,
      titleTextStyle: TextStyle(
        color: Palette.white,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    textTheme: TextTheme(
      displayLarge: TextStyle(
        color: Palette.white,
        fontSize: 24,
        fontWeight: FontWeight.bold,
      ),
      bodyLarge: TextStyle(
        color: Palette.text1,
        fontSize: 14,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderSide: BorderSide(color: Palette.darkGrey),
        borderRadius: BorderRadius.circular(8),
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: Palette.darkGrey),
        borderRadius: BorderRadius.circular(8),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: Palette.primaryColor),
        borderRadius: BorderRadius.circular(8),
      ),
    ),
    dividerColor: Palette.dividerColor,
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Palette.primaryColor,
        foregroundColor: Palette.white,
      ),
    ),
  );

  static ThemeData theme = ThemeData(
    useMaterial3: false,
    primaryColor: Palette.primaryColor,
    scaffoldBackgroundColor: Palette.backgroundColor,
    colorScheme: ColorScheme.fromSeed(seedColor: Palette.primaryColor),
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.backgroundColor,
      elevation: 0.0,
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Palette.primaryColor,
    ),
  );
}
