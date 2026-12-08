import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';

const String themeStorageKey = 'am_pm_theme_mode';
const String themeOptionsStorageKey = 'am_pm_theme_options';

/// Built-in accent color choices (`AMPM-072`).
enum AccentPalette {
  rose('Rose', Color(0xffB36370)),
  sage('Sage', Color(0xff4E7A62)),
  slate('Slate', Color(0xff4B6B8A)),
  amber('Amber', Color(0xffB4692D)),
  plum('Plum', Color(0xff7B5B8E));

  final String label;
  final Color color;
  const AccentPalette(this.label, this.color);

  static AccentPalette fromName(dynamic raw) {
    if (raw is String) {
      for (final option in AccentPalette.values) {
        if (option.name == raw) return option;
      }
    }
    return AccentPalette.rose;
  }
}

/// Persisted appearance preferences (`AMPM-072`): pure-black AMOLED dark mode
/// and accent color selection. UI-only preference (excluded from backups).
class ThemeOptions {
  final bool amoledDark;
  final AccentPalette accent;

  const ThemeOptions({
    this.amoledDark = false,
    this.accent = AccentPalette.rose,
  });

  ThemeOptions copyWith({
    bool? amoledDark,
    AccentPalette? accent,
  }) {
    return ThemeOptions(
      amoledDark: amoledDark ?? this.amoledDark,
      accent: accent ?? this.accent,
    );
  }

  Map<String, dynamic> toJson() => {
        'amoledDark': amoledDark,
        'accent': accent.name,
      };

  factory ThemeOptions.fromJson(Map<String, dynamic> json) {
    return ThemeOptions(
      amoledDark: json['amoledDark'] == true,
      accent: AccentPalette.fromName(json['accent']),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ThemeOptions &&
        other.amoledDark == amoledDark &&
        other.accent == accent;
  }

  @override
  int get hashCode => Object.hash(amoledDark, accent);
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  final sessionManager = ref.watch(sessionManagerProvider);
  return ThemeModeNotifier(sessionManager);
});

final themeOptionsProvider =
    StateNotifierProvider<ThemeOptionsNotifier, ThemeOptions>((ref) {
  final sessionManager = ref.watch(sessionManagerProvider);
  return ThemeOptionsNotifier(sessionManager);
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  final SessionManager _sessionManager;

  ThemeModeNotifier(this._sessionManager)
      : super(_loadInitialThemeMode(_sessionManager));

  static ThemeMode _loadInitialThemeMode(SessionManager sessionManager) {
    try {
      final raw = sessionManager.getRaw(themeStorageKey);
      if (raw == null) return ThemeMode.system;
      if (raw is String) {
        for (final mode in ThemeMode.values) {
          if (mode.name == raw) return mode;
        }
      } else if (raw is bool) {
        return raw ? ThemeMode.dark : ThemeMode.light;
      }
      sessionManager.preserveCorruptValue(
        name: 'theme_mode',
        rawValue: raw,
      );
    } catch (e) {
      AppLogger.logWarning(
        'Error loading theme mode: $e',
        tag: 'ThemeModeNotifier',
      );
    }
    return ThemeMode.system;
  }

  Future<bool> toggleTheme(ThemeMode mode) async {
    try {
      await _sessionManager.storeBuiltInType(themeStorageKey, mode.name);
      state = mode;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting theme mode: $e',
        tag: 'ThemeModeNotifier',
      );
      return false;
    }
  }
}

class ThemeOptionsNotifier extends StateNotifier<ThemeOptions> {
  final SessionManager _sessionManager;

  ThemeOptionsNotifier(this._sessionManager)
      : super(_loadInitial(_sessionManager));

  static ThemeOptions _loadInitial(SessionManager sessionManager) {
    try {
      final raw = sessionManager.getRaw(themeOptionsStorageKey);
      if (raw == null) return const ThemeOptions();
      if (raw is String) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return ThemeOptions.fromJson(decoded);
        }
      }
      sessionManager.preserveCorruptValue(
        name: 'theme_options',
        rawValue: raw,
      );
    } catch (e) {
      AppLogger.logWarning(
        'Error loading theme options: $e',
        tag: 'ThemeOptionsNotifier',
      );
    }
    return const ThemeOptions();
  }

  Future<bool> setAmoledDark(bool enabled) =>
      _save(state.copyWith(amoledDark: enabled));

  Future<bool> setAccent(AccentPalette accent) =>
      _save(state.copyWith(accent: accent));

  Future<bool> _save(ThemeOptions next) async {
    try {
      await _sessionManager.storeBuiltInType(
        themeOptionsStorageKey,
        jsonEncode(next.toJson()),
      );
      state = next;
      return true;
    } catch (e) {
      AppLogger.logError(
        'Error persisting theme options: $e',
        tag: 'ThemeOptionsNotifier',
      );
      return false;
    }
  }
}

class AmPmTheme {
  static ThemeData buildLightTheme({
    AccentPalette accent = AccentPalette.rose,
  }) {
    final primary = accent.color;
    return ThemeData(
      brightness: Brightness.light,
      primaryColor: primary,
      scaffoldBackgroundColor: Palette.backgroundColor,
      colorScheme: ColorScheme.light(
        primary: primary,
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
      textTheme: const TextTheme(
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
          borderSide: const BorderSide(color: Palette.borderColor),
          borderRadius: BorderRadius.circular(8),
        ),
        enabledBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Palette.borderColor),
          borderRadius: BorderRadius.circular(8),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: primary),
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      dividerColor: Palette.dividerColor,
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Palette.white,
        ),
      ),
    );
  }

  static ThemeData buildDarkTheme({
    AccentPalette accent = AccentPalette.rose,
    bool amoled = false,
  }) {
    final primary = accent.color;
    final bg = amoled ? Palette.black : Palette.grey;
    final surface = amoled ? const Color(0xff0A0A0A) : Palette.text2;
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: primary,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.dark(
        primary: primary,
        secondary: Palette.bg3,
        surface: surface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        elevation: 0,
        titleTextStyle: const TextStyle(
          color: Palette.white,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      textTheme: const TextTheme(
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
          borderSide: BorderSide(color: primary),
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      dividerColor: Palette.dividerColor,
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Palette.white,
        ),
      ),
    );
  }

  static ThemeData lightTheme = buildLightTheme();
  static ThemeData darkTheme = buildDarkTheme();
}
