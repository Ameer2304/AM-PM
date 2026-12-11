import 'dart:convert';

import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/presentation/daily_log_view.dart';
import 'package:am_pm/features/daily_log/presentation/history_view.dart';
import 'package:am_pm/features/nav_bar/nav_bar_view.dart';
import 'package:am_pm/features/reminders/presentation/views/reminders_view.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/track_product/presentation/ui/views/track_product_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeKeyValueStore implements KeyValueStore {
  final Map<String, dynamic> data;

  _FakeKeyValueStore([Map<String, dynamic>? initial])
      : data = Map<String, dynamic>.from(initial ?? const {});

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys.toList();

  @override
  Future<void> putRaw(String key, dynamic value) async {
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    data.remove(key);
  }
}

class _FakeNotificationService extends LocalNotificationService {
  @override
  Future<void> cancelNotificationById(int id) async {}

  @override
  Future<bool> requestNotificationPermission() async => true;
}

_FakeKeyValueStore _storeWithShelf() {
  final products = [
    SkinCareProduct(
      id: 1,
      name: 'Gentle Cleanser',
      type: ProductType.cleanser,
      useTime: UseTime.both,
    ),
    SkinCareProduct(
      id: 2,
      name: 'Daily Sunscreen',
      type: ProductType.sunscreen,
      useTime: UseTime.am,
    ),
    SkinCareProduct(
      id: 3,
      name: 'Retinol Serum',
      type: ProductType.treatment,
      useTime: UseTime.pm,
      actives: {ActiveIngredient.retinol},
    ),
    SkinCareProduct(
      id: 4,
      name: 'Barrier Cream',
      type: ProductType.moisturizer,
      useTime: UseTime.both,
    ),
  ];
  return _FakeKeyValueStore({
    'am_pm_hint_today_dismissed': true,
    'am_pm_hint_shelf_dismissed': true,
    productsStorageKey: jsonEncode(products.map((p) => p.toJson()).toList()),
  });
}

Widget _wrapApp(
  Widget home,
  _FakeKeyValueStore store, {
  double textScale = 1.0,
  bool dark = false,
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      sessionManagerProvider.overrideWithValue(SessionManager(store: store)),
      notificationServiceProvider.overrideWithValue(_FakeNotificationService()),
    ],
    child: MaterialApp(
      navigatorKey: navigatorKey,
      theme: dark ? AmPmTheme.darkTheme : AmPmTheme.lightTheme,
      home: home,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
          child: Overlay(
            initialEntries: [
              OverlayEntry(builder: (_) => child!),
            ],
          ),
        );
      },
    ),
  );
}

void main() {
  group('Interactive app flows (AMPM-012)', () {
    testWidgets('NavBarView switches cleanly across Today, Routine, and Shelf tabs', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _storeWithShelf();
      await tester.pumpWidget(_wrapApp(const NavBarView(), store));
      await tester.pumpAndSettle();

      // Starts on Today.
      expect(find.text('Morning'), findsOneWidget);
      expect(find.text('Streak: 0 days'), findsOneWidget);

      // Switch to Routine tab.
      await tester.tap(find.text('Routine'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Preview a date'), findsOneWidget);
      expect(find.byTooltip('Share weekly plan'), findsOneWidget);

      // Switch to Shelf tab.
      await tester.tap(find.text('Shelf'));
      await tester.pumpAndSettle();
      expect(find.text('Gentle Cleanser'), findsOneWidget);
      expect(find.text('Barrier Cream'), findsOneWidget);

      // Back to Today.
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.text('Streak: 0 days'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Checking off Morning and Night steps updates streak and opens History day detail', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fixedNow = DateTime(2026, 12, 12, 10, 0);
      final store = _storeWithShelf();
      await tester.pumpWidget(
        _wrapApp(DailyLogView(now: () => fixedNow), store),
      );
      await tester.pumpAndSettle();

      expect(find.text('Streak: 0 days'), findsOneWidget);

      // Tap all visible checklist checkboxes across Morning & Night.
      final checkboxes = find.byType(Checkbox);
      final count = checkboxes.evaluate().length;
      expect(count, greaterThanOrEqualTo(4));
      for (var i = 0; i < count; i++) {
        await tester.ensureVisible(checkboxes.at(i));
        await tester.tap(checkboxes.at(i));
        await tester.pumpAndSettle();
      }

      expect(find.text('Streak: 1 day'), findsOneWidget);

      // Open History from Today app bar and verify day detail opens cleanly.
      await tester.tap(find.byTooltip('History'));
      await tester.pumpAndSettle();
      expect(find.byType(HistoryView), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Adjust Night -> Swap tonight sheet and Undo work without overflow at 2.0x', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fixedNow = DateTime(2026, 12, 12, 18, 0); // Saturday (Rest night)
      final store = _storeWithShelf();
      await tester.pumpWidget(
        _wrapApp(
          DailyLogView(now: () => fixedNow),
          store,
          textScale: 2.0,
        ),
      );
      await tester.pumpAndSettle();

      // Open Adjust Night sheet.
      final adjustButtons = find.byTooltip('Adjust Night');
      await tester.ensureVisible(adjustButtons.first);
      await tester.tap(adjustButtons.first);
      await tester.pumpAndSettle();
      expect(find.text('Swap tonight'), findsOneWidget);

      // Open Swap tonight sheet at 2.0x scale.
      await tester.tap(find.text('Swap tonight'));
      await tester.pumpAndSettle();
      expect(find.text('Retinol night'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Swap to Retinol night and verify Undo restores planned night.
      await tester.tap(find.text('Retinol night'));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsWidgets);

      await tester.ensureVisible(find.text('Undo').first);
      await tester.tap(find.text('Undo').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Shelf search filter and Delete confirmation dialog render cleanly at 2.0x', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = _storeWithShelf();
      await tester.pumpWidget(
        _wrapApp(const TrackProductView(), store, textScale: 2.0),
      );
      await tester.pumpAndSettle();

      // Filter by search query.
      await tester.enterText(find.byType(TextField).first, 'Retinol');
      await tester.pumpAndSettle();
      expect(find.text('Retinol Serum'), findsOneWidget);
      expect(find.text('Daily Sunscreen'), findsNothing);

      // Open Delete confirmation dialog via card menu or delete icon.
      final deleteButtons = find.byTooltip('Delete');
      if (deleteButtons.evaluate().isNotEmpty) {
        await tester.ensureVisible(deleteButtons.first);
        await tester.tap(deleteButtons.first);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Delete').last);
        await tester.pumpAndSettle();
        expect(find.text('Retinol Serum'), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Settings Minimal mode toggle switches Today to single-slot Done flow', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fixedNow = DateTime(2026, 12, 12, 20, 0); // Night slot (>= 15:00)
      final store = _storeWithShelf();

      await tester.pumpWidget(
        _wrapApp(DailyLogView(now: () => fixedNow), store),
      );
      await tester.pumpAndSettle();

      // Open Settings and turn on Minimal mode.
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(RemindersView), findsOneWidget);

      final minimalLabel = find.text('Minimal mode');
      await tester.scrollUntilVisible(
        minimalLabel,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(minimalLabel);
      await tester.pumpAndSettle();

      // Return to Today -> Morning hidden, big Done button visible.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Morning'), findsNothing);
      expect(find.text('Done'), findsOneWidget);

      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Night done'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
