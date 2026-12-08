import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:am_pm/cores/cores.dart';

const String themeStorageKey = 'am_pm_theme_mode';
const String themeOptionsStorageKey = 'am_pm_theme_options';

/// Reusable Material 3 Expressive shape tokens (`AMPM-024`).
class AmPmShapes {
  static const double cardRadius = 20.0;
  static const double chipRadius = 12.0;
  static const double inputRadius = 14.0;
  static const double sheetRadius = 28.0;
  static const double dialogRadius = 28.0;
  static const double fabRadius = 18.0;
}

/// Motion helper respecting Android's "Remove animations" setting (`AMPM-025`).
class AmPmMotion {
  static const Curve emphasized = Curves.easeOutCubic;

  static Duration duration(
    BuildContext context, {
    Duration normal = const Duration(milliseconds: 240),
  }) {
    return MediaQuery.disableAnimationsOf(context) ? Duration.zero : normal;
  }
}

/// Built-in accent color seeds for M3 Expressive tonal palettes (`AMPM-072`).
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
/// and accent color seed selection. UI-only preference (excluded from backups).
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

/// Material Design 3 Expressive theme builder (`AMPM-024` + `AMPM-072`).
class AmPmTheme {
  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required bool isDark,
  }) {
    final baseText = isDark
        ? Typography.material2021().white
        : Typography.material2021().black;

    final textTheme = baseText.apply(
      fontFamily: Assets.poppins,
      bodyColor: colorScheme.onSurface,
      displayColor: colorScheme.onSurface,
    ).copyWith(
      headlineSmall: TextStyle(
        fontFamily: Assets.poppins,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: colorScheme.onSurface,
      ),
      titleLarge: TextStyle(
        fontFamily: Assets.poppins,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: colorScheme.onSurface,
      ),
      titleMedium: TextStyle(
        fontFamily: Assets.poppins,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      labelLarge: TextStyle(
        fontFamily: Assets.poppins,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
      colorScheme: colorScheme,
      fontFamily: Assets.poppins,
      primaryColor: colorScheme.primary,
      scaffoldBackgroundColor: colorScheme.surface,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: Assets.poppins,
          color: colorScheme.onSurface,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.secondaryContainer,
        indicatorShape: const StadiumBorder(),
        elevation: 0,
        height: 74,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected
                ? colorScheme.onSecondaryContainer
                : colorScheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: Assets.poppins,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected
                ? colorScheme.onSurface
                : colorScheme.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colorScheme.surfaceContainer,
        indicatorColor: colorScheme.secondaryContainer,
        indicatorShape: const StadiumBorder(),
        selectedIconTheme: IconThemeData(
          size: 24,
          color: colorScheme.onSecondaryContainer,
        ),
        unselectedIconTheme: IconThemeData(
          size: 24,
          color: colorScheme.onSurfaceVariant,
        ),
        selectedLabelTextStyle: TextStyle(
          fontFamily: Assets.poppins,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontFamily: Assets.poppins,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AmPmShapes.cardRadius),
        ),
        margin: EdgeInsets.zero,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primaryContainer,
        foregroundColor: colorScheme.onPrimaryContainer,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AmPmShapes.fabRadius),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          elevation: 0,
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: Assets.poppins,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: Assets.poppins,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.primary,
          side: BorderSide(color: colorScheme.outline),
          minimumSize: const Size(0, 48),
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: Assets.poppins,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.primary,
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: Assets.poppins,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        selectedColor: colorScheme.secondaryContainer,
        disabledColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        side: BorderSide(color: colorScheme.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AmPmShapes.chipRadius),
        ),
        labelStyle: TextStyle(
          fontFamily: Assets.poppins,
          color: colorScheme.onSurface,
          fontWeight: FontWeight.w500,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStateProperty.all(const StadiumBorder()),
          side: WidgetStateProperty.all(
            BorderSide(color: colorScheme.outlineVariant),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.secondaryContainer;
            }
            return colorScheme.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.onSecondaryContainer;
            }
            return colorScheme.onSurface;
          }),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onPrimary;
          }
          return colorScheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.surfaceContainerHighest;
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        border: OutlineInputBorder(
          borderSide: BorderSide(color: colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(AmPmShapes.inputRadius),
        ),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(AmPmShapes.inputRadius),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: colorScheme.primary, width: 1.8),
          borderRadius: BorderRadius.circular(AmPmShapes.inputRadius),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AmPmShapes.sheetRadius),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AmPmShapes.dialogRadius),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
      ),
      dividerColor: colorScheme.outlineVariant,
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        iconColor: colorScheme.onSurfaceVariant,
      ),
    );
  }

  static ThemeData buildLightTheme({
    AccentPalette accent = AccentPalette.rose,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent.color,
      brightness: Brightness.light,
    );
    return _buildTheme(colorScheme: scheme, isDark: false);
  }

  static ThemeData buildDarkTheme({
    AccentPalette accent = AccentPalette.rose,
    bool amoled = false,
  }) {
    final base = ColorScheme.fromSeed(
      seedColor: accent.color,
      brightness: Brightness.dark,
    );
    final scheme = amoled
        ? base.copyWith(
            surface: Palette.black,
            surfaceContainerLowest: Palette.black,
            surfaceContainerLow: const Color(0xff0E0E11),
            surfaceContainer: const Color(0xff141418),
            surfaceContainerHigh: const Color(0xff1C1C22),
            surfaceContainerHighest: const Color(0xff25252D),
          )
        : base;
    return _buildTheme(colorScheme: scheme, isDark: true);
  }

  static ThemeData lightTheme = buildLightTheme();
  static ThemeData darkTheme = buildDarkTheme();
}
