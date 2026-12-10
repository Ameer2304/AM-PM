import 'dart:convert';

import 'package:am_pm/cores/cores.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeStore implements KeyValueStore {
  final Map<String, dynamic> data = {};
  bool throwOnWrite = false;

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys.toList();

  @override
  Future<void> putRaw(String key, dynamic value) async {
    if (throwOnWrite) throw StateError('Disk full');
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    data.remove(key);
  }
}

void main() {
  group('ThemeOptions and AmPmTheme (AMPM-072)', () {
    test('every accent x light/dark/AMOLED combination builds valid ThemeData with pure black AMOLED', () {
      for (final accent in AccentPalette.values) {
        final light = AmPmTheme.buildLightTheme(accent: accent);
        expect(light.useMaterial3, isTrue);
        expect(light.brightness, Brightness.light);
        expect(light.colorScheme.brightness, Brightness.light);

        final dark = AmPmTheme.buildDarkTheme(accent: accent, amoled: false);
        expect(dark.useMaterial3, isTrue);
        expect(dark.brightness, Brightness.dark);
        expect(dark.scaffoldBackgroundColor, isNot(Colors.black));

        final amoled = AmPmTheme.buildDarkTheme(accent: accent, amoled: true);
        expect(amoled.useMaterial3, isTrue);
        expect(amoled.brightness, Brightness.dark);
        expect(amoled.scaffoldBackgroundColor, Palette.black);
        expect(amoled.colorScheme.surface, Palette.black);
        expect(amoled.colorScheme.surfaceContainerLowest, Palette.black);
      }
    });

    test('ThemeOptionsNotifier persists, recovers corrupt payloads, and preserves state on failure', () async {
      final corruptStore = _FakeStore()..data[themeOptionsStorageKey] = 42;
      final corruptNotifier =
          ThemeOptionsNotifier(SessionManager(store: corruptStore));
      expect(corruptNotifier.state, const ThemeOptions());
      expect(
        corruptStore.keys.any((k) => '$k'.startsWith('am_pm_corrupt_theme_options_')),
        isTrue,
      );

      final store = _FakeStore();
      final notifier = ThemeOptionsNotifier(SessionManager(store: store));
      expect(await notifier.setAmoledDark(true), isTrue);
      expect(await notifier.setAccent(AccentPalette.sage), isTrue);
      expect(
        ThemeOptions.fromJson(
          jsonDecode(store.data[themeOptionsStorageKey] as String)
              as Map<String, dynamic>,
        ),
        const ThemeOptions(amoledDark: true, accent: AccentPalette.sage),
      );

      store.throwOnWrite = true;
      expect(await notifier.setAccent(AccentPalette.plum), isFalse);
      expect(notifier.state.accent, AccentPalette.sage);
    });
  });

  group('AmPmShapes & AmPmMotion (AMPM-024 / AMPM-025)', () {
    test('shape tokens and motion curve are defined with positive values', () {
      expect(AmPmShapes.cardRadius, greaterThan(0));
      expect(AmPmShapes.chipRadius, greaterThan(0));
      expect(AmPmShapes.inputRadius, greaterThan(0));
      expect(AmPmShapes.sheetRadius, greaterThan(0));
      expect(AmPmShapes.dialogRadius, greaterThan(0));
      expect(AmPmShapes.fabRadius, greaterThan(0));
      expect(AmPmMotion.emphasized, isNotNull);
    });

    testWidgets('AmPmMotion.duration respects MediaQuery disableAnimations', (tester) async {
      Duration? normalDuration;
      Duration? reducedDuration;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: false),
          child: Builder(
            builder: (context) {
              normalDuration = AmPmMotion.duration(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(normalDuration, const Duration(milliseconds: 240));

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              reducedDuration = AmPmMotion.duration(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(reducedDuration, Duration.zero);
    });
  });
}
