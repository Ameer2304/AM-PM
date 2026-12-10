import 'dart:convert';

import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/cores/network/http_json_client.dart';
import 'package:am_pm/features/about/about_view.dart';
import 'package:am_pm/features/about/diagnostic_logs_view.dart';
import 'package:am_pm/features/about/whats_new.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/skin_diary_entry.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/daily_log_view.dart';
import 'package:am_pm/features/daily_log/presentation/history_view.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/skin_diary_notifier.dart';
import 'package:am_pm/features/daily_log/presentation/skin_diary_view.dart';
import 'package:am_pm/features/onboarding/presentation/onboarding_wizard_view.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/presentation/notifiers/reminder_settings_notifier.dart';
import 'package:am_pm/features/reminders/presentation/views/reminders_view.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/minimal_mode_notifier.dart';
import 'package:am_pm/features/routine/presentation/views/routine_templates_view.dart';
import 'package:am_pm/features/routine/presentation/views/routine_view.dart';
import 'package:am_pm/features/routine/presentation/views/travel_mode_view.dart';
import 'package:am_pm/features/track_product/domain/entities/expiry_reminder.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/avoid_list_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/ingredient_notes_notifier.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
import 'package:am_pm/features/track_product/presentation/ui/components/add_product_bm.dart';
import 'package:am_pm/features/track_product/presentation/ui/components/online_lookup_sheet.dart';
import 'package:am_pm/features/track_product/presentation/ui/views/avoid_list_view.dart';
import 'package:am_pm/features/track_product/presentation/ui/views/ingredient_guide_view.dart';
import 'package:am_pm/features/track_product/presentation/ui/views/track_product_view.dart';
import 'package:am_pm/features/track_product/presentation/ui/views/wishlist_checker_view.dart';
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

Widget _wrapAtScale2(
  Widget child,
  _FakeKeyValueStore store, {
  bool dark = false,
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      sessionManagerProvider.overrideWithValue(SessionManager(store: store)),
      notificationServiceProvider
          .overrideWithValue(_FakeNotificationService()),
    ],
    child: MaterialApp(
      navigatorKey: navigatorKey,
      theme: dark ? AmPmTheme.darkTheme : AmPmTheme.lightTheme,
      home: child,
      builder: (context, widget) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: const TextScaler.linear(2.0)),
          child: Overlay(
            initialEntries: [
              OverlayEntry(builder: (_) => widget!),
            ],
          ),
        );
      },
    ),
  );
}

_FakeKeyValueStore _populatedStore() {
  final now = DateTime.now();
  final todayKey = StreakCalculator.dateKey(now);
  final products = [
    SkinCareProduct(
      id: 1,
      name: 'Gentle Hydrating Cleanser',
      type: ProductType.cleanser,
      useTime: UseTime.both,
    ),
    SkinCareProduct(
      id: 2,
      name: 'Retinol Night Renewal Serum',
      type: ProductType.treatment,
      useTime: UseTime.pm,
      actives: {ActiveIngredient.retinol},
    ),
    SkinCareProduct(
      id: 3,
      name: 'Daily Mineral Sunscreen SPF 50',
      type: ProductType.sunscreen,
      useTime: UseTime.am,
    ),
  ];
  const log = DailyLogRecord(
    amCheckedIds: {1, 3},
    pmCheckedIds: {},
    done: false,
  );
  return _FakeKeyValueStore({
    productsStorageKey: jsonEncode(products.map((p) => p.toJson()).toList()),
    dailyLogStorageKey: jsonEncode({todayKey: log.toJson()}),
  });
}

/// Populated store whose last [days] days before today are all done.
_FakeKeyValueStore _streakStore(int days) {
  final store = _populatedStore();
  final now = DateTime.now();
  store.data[dailyLogStorageKey] = jsonEncode({
    for (var i = 1; i <= days; i++)
      StreakCalculator.dateKey(DateTime(now.year, now.month, now.day - i)):
          const DailyLogRecord(done: true).toJson(),
  });
  return store;
}

void main() {
  testWidgets('Streak milestone label wraps at textScale 2.0 and only shows from 7 days',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    Future<void> pumpStreak(int days) async {
      await tester.pumpWidget(
        _wrapAtScale2(const DailyLogView(), _streakStore(days)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await pumpStreak(10);
    expect(find.text('Streak: 10 days'), findsOneWidget);
    expect(find.text('7-day streak'), findsOneWidget);
    expect(find.text('Nice and steady.'), findsOneWidget);

    await pumpStreak(100);
    expect(find.text('100-day streak'), findsOneWidget);
    expect(find.text('7-day streak'), findsNothing);

    await pumpStreak(5);
    expect(find.text('Streak: 5 days'), findsOneWidget);
    expect(find.text('Nice and steady.'), findsNothing);
  });

  testWidgets('DailyLogView and Adjust sheet do not overflow at textScale 2.0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrapAtScale2(const DailyLogView(), _populatedStore()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Morning'), findsOneWidget);

    final adjustNight = find.byTooltip('Adjust Night');
    await tester.ensureVisible(adjustNight);
    await tester.tap(adjustNight);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Skip this routine'), findsOneWidget);
  });

  testWidgets('HistoryView and Day sheet do not overflow at textScale 2.0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrapAtScale2(const HistoryView(), _populatedStore()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('History'), findsOneWidget);

    final today = DateTime.now();
    final todayFinder = find.text('${today.day}').last;
    await tester.ensureVisible(todayFinder);
    await tester.tap(todayFinder);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Morning'), findsOneWidget);
  });

  testWidgets('RemindersView does not overflow at textScale 2.0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrapAtScale2(const RemindersView(), _populatedStore()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Reminders'), findsOneWidget);
    expect(find.text('Notification sound and vibration'), findsOneWidget);
    expect(find.text('Backup'), findsOneWidget);
    expect(find.text('Export history as CSV'), findsOneWidget);

    final irritationRow = find.text('Skin feels irritated');
    await tester.ensureVisible(irritationRow);
    await tester.tap(irritationRow);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('How strong is the irritation?'), findsOneWidget);
  });

  testWidgets(
      'AddProductBottomSheet disables PAO chips without opened date at textScale 2.0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrapAtScale2(
        const Scaffold(body: AddProductBottomSheet()),
        _populatedStore(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Set the opened date first'), findsOneWidget);
    for (final label in ['3M', '6M', '12M', '18M', '24M', '36M']) {
      expect(find.text(label), findsOneWidget);
      final chip = tester.widget<ChoiceChip>(
        find.ancestor(of: find.text(label), matching: find.byType(ChoiceChip)),
      );
      expect(chip.onSelected, isNull);
    }
  });

  testWidgets(
      'AddProductBottomSheet PAO chips wrap, set expiry, and toggle helper at textScale 2.0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final leapProduct = SkinCareProduct(
      id: 10,
      name: 'Test Serum',
      openedDate: DateTime(2028, 1, 31),
    );
    await tester.pumpWidget(
      _wrapAtScale2(
        Scaffold(body: AddProductBottomSheet(product: leapProduct)),
        _populatedStore(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Set the opened date first'), findsNothing);

    final chip12m = find.text('12M');
    await tester.ensureVisible(chip12m);
    await tester.tap(chip12m);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Jan 31, 2029'), findsOneWidget);
    expect(
      find.text('Expiry set from opened date + 12M. You can change it.'),
      findsOneWidget,
    );

    // Tapping the selected chip again clears only the helper text and keeps the date.
    await tester.tap(chip12m);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Jan 31, 2029'), findsOneWidget);
    expect(
      find.text('Expiry set from opened date + 12M. You can change it.'),
      findsNothing,
    );
  });

  testWidgets(
      'PAO chip clears impossible expiry reminder and shows existing message',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    // Opened 3 months ago + 3M PAO = today, making a 1-month reminder impossible.
    final opened = DateTime(now.year, now.month - 3, now.day);
    final farExpiry = DateTime(now.year + 1, now.month, now.day);
    final product = SkinCareProduct(
      id: 11,
      name: 'Reminder Serum',
      openedDate: opened,
      expiryDate: farExpiry,
      expiryReminder: ExpiryReminder.oneMonthBefore,
    );

    await tester.pumpWidget(
      _wrapAtScale2(
        Scaffold(body: AddProductBottomSheet(product: product)),
        _populatedStore(),
      ),
    );
    await tester.pumpAndSettle();
    // Selected label + collapsed dropdown option both hold "1 month before".
    expect(find.text('1 month before'), findsNWidgets(2));
    expect(find.text('No reminder'), findsOneWidget);

    final chip3m = find.text('3M');
    await tester.ensureVisible(chip3m);
    await tester.tap(chip3m);
    await tester.pump();
    expect(
      find.text('Reminder is less than 1 month before the expiry date.'),
      findsOneWidget,
    );
    // Selected label resets to "No reminder" (selected header + dropdown item).
    expect(find.text('No reminder'), findsNWidgets(2));
    expect(find.text('1 month before'), findsOneWidget);
    // Let the 2-second toast overlay timer complete cleanly before test teardown.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('TrackProductView Actives overview wraps without overflow at textScale 2.0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Empty shelf hides Actives overview.
    await tester.pumpWidget(
      _wrapAtScale2(const TrackProductView(), _FakeKeyValueStore()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Actives overview'), findsNothing);

    // Populated shelf with duplicate retinol and an expired product.
    final now = DateTime.now();
    final products = [
      SkinCareProduct(
        id: 1,
        name: 'Retinol A',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
      ),
      SkinCareProduct(
        id: 2,
        name: 'Retinol B',
        type: ProductType.serum,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
      ),
      SkinCareProduct(
        id: 3,
        name: 'Old SPF',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
        expiryDate: DateTime(now.year, now.month, now.day - 2),
      ),
    ];
    final store = _FakeKeyValueStore({
      productsStorageKey: jsonEncode(products.map((p) => p.toJson()).toList()),
    });

    await tester.pumpWidget(_wrapAtScale2(const TrackProductView(), store));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Collapsed by default.
    expect(find.text('Actives overview'), findsOneWidget);
    expect(find.text('2 products contain retinol'), findsNothing);

    await tester.tap(find.text('Actives overview'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.text('Retinol: 2'), findsOneWidget);
    expect(find.text('Expired excluded: 1'), findsOneWidget);
    expect(find.text('2 products contain retinol'), findsOneWidget);
    expect(
      find.textContaining('Weekly plan: 2 retinol nights'),
      findsOneWidget,
    );
  });

  testWidgets('RoutineView date preview wraps and returns to live plan at textScale 2.0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final products = [
      SkinCareProduct(
        id: 1,
        name: 'Gentle Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.both,
        expiryDate: DateTime(now.year, now.month, now.day + 5),
      ),
      SkinCareProduct(
        id: 2,
        name: 'Daily Sunscreen',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
      ),
    ];
    final store = _FakeKeyValueStore({
      productsStorageKey: jsonEncode(products.map((p) => p.toJson()).toList()),
    });

    await tester.pumpWidget(_wrapAtScale2(const RoutineView(), store));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final previewButton = find.byTooltip('Preview a date');
    expect(previewButton, findsOneWidget);
    await tester.tap(previewButton);
    await tester.pumpAndSettle();

    // Pick a date (advance by 10 days using the date picker or confirm OK on today).
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('not your live schedule'), findsOneWidget);

    final backToLive = find.text('Back to live plan');
    expect(backToLive, findsOneWidget);
    await tester.ensureVisible(backToLive);
    await tester.tap(backToLive);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('not your live schedule'), findsNothing);
  });

  testWidgets('AboutView displays version, privacy, medical disclaimer, and What\'s new at textScale 2.0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrapAtScale2(const AboutView(), _populatedStore()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('About'), findsOneWidget);
    expect(find.text('AM/PM'), findsOneWidget);
    expect(find.text('Version $kAppVersion'), findsOneWidget);
    expect(find.text('This app is not medical advice.'), findsOneWidget);
    expect(find.text("What's new"), findsOneWidget);
    for (final bullet in whatsNewForVersion(kAppVersion)) {
      expect(find.text(bullet), findsOneWidget);
    }
    expect(find.text('Privacy'), findsOneWidget);
  });

  testWidgets(
      'RemindersView experience level chips and retinol buffer switch wrap without overflow at textScale 2.0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrapAtScale2(const RemindersView(), _populatedStore()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Preset chips and neutral note are visible and wrap cleanly.
    final beginnerChip = find.text('Beginner');
    await tester.ensureVisible(beginnerChip);
    await tester.pumpAndSettle();
    expect(beginnerChip, findsOneWidget);
    expect(find.text('Intermediate'), findsOneWidget);
    expect(find.text('Advanced'), findsOneWidget);
    expect(find.text('Custom'), findsNothing);
    expect(
      find.text('Presets are app conventions to start from, not medical advice.'),
      findsOneWidget,
    );

    // Selecting Beginner updates steppers to 1/1/1; tapping + on retinol yields Custom.
    await tester.tap(beginnerChip);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final incMask = find.byTooltip('Increase mask nights');
    await tester.ensureVisible(incMask);
    await tester.tap(incMask);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final customChip = find.text('Custom');
    await tester.ensureVisible(customChip);
    expect(customChip, findsOneWidget);
    final customWidget = tester.widget<ChoiceChip>(
      find.ancestor(of: customChip, matching: find.byType(ChoiceChip)),
    );
    expect(customWidget.onSelected, isNull);

    // Retinol buffer switch wraps and toggles without overflow.
    final bufferTitle = find.text('Buffer retinol with moisturizer');
    await tester.ensureVisible(bufferTitle);
    await tester.pumpAndSettle();
    expect(bufferTitle, findsOneWidget);
    expect(
      find.text(
        'On retinol nights, moisturizer goes on before the retinol. A common technique; optional.',
      ),
      findsOneWidget,
    );
    await tester.tap(bufferTitle);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Reset to defaults restores Intermediate (no Custom chip) and turns buffer off.
    final resetBtn = find.text('Reset to defaults');
    await tester.ensureVisible(resetBtn);
    await tester.tap(resetBtn);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Custom'), findsNothing);
  });

  testWidgets(
      'Product step notes render and wrap cleanly on Routine and Today in light and dark mode at textScale 2.0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const longNote =
        'Apply a pea-sized amount on dry skin, wait 2 minutes, and avoid the eye area now';
    expect(longNote.length, SkinCareProduct.maxNoteLength);

    final notedProducts = [
      SkinCareProduct(
        id: 1,
        name: 'Gentle Hydrating Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.both,
        note: longNote,
      ),
      SkinCareProduct(
        id: 2,
        name: 'Barrier Moisturizer',
        type: ProductType.moisturizer,
        useTime: UseTime.both,
      ),
      SkinCareProduct(
        id: 3,
        name: 'Daily Mineral Sunscreen SPF 50',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
        note: 'two fingers',
      ),
    ];
    final store = _FakeKeyValueStore({
      productsStorageKey:
          jsonEncode(notedProducts.map((p) => p.toJson()).toList()),
    });

    for (final dark in [false, true]) {
      await tester.pumpWidget(
        _wrapAtScale2(const RoutineView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(longNote), findsWidgets);
      expect(find.text('two fingers'), findsOneWidget);

      await tester.pumpWidget(
        _wrapAtScale2(const DailyLogView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(longNote), findsWidgets);
      expect(find.text('two fingers'), findsOneWidget);
    }
  });

  testWidgets(
      'AddProductBottomSheet Note (optional) enforces 80-char limit and shows counter at textScale 2.0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrapAtScale2(
        const Scaffold(body: AddProductBottomSheet()),
        _populatedStore(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final noteLabel = find.text('Note (optional)');
    await tester.ensureVisible(noteLabel);
    expect(noteLabel, findsOneWidget);

    final noteField = find.widgetWithText(
      TextFormField,
      'e.g. wait 2 min, pea-sized amount',
    );
    await tester.ensureVisible(noteField);
    final eightyOne = 'a' * (SkinCareProduct.maxNoteLength + 1);
    await tester.enterText(noteField, eightyOne);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final fieldWidget = tester.widget<TextFormField>(noteField);
    expect(fieldWidget.controller!.text.length, SkinCareProduct.maxNoteLength);
    expect(find.text('80/80'), findsOneWidget);
  });

  testWidgets(
      'Skip reason chips and History monthly skip summary wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final store = _populatedStore();
      await tester.pumpWidget(
        _wrapAtScale2(const DailyLogView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Skip Night in one tap from Adjust sheet.
      final adjustNight = find.byTooltip('Adjust Night');
      await tester.ensureVisible(adjustNight);
      await tester.tap(adjustNight);
      await tester.pumpAndSettle();

      final skipBtn = find.text('Skip this routine');
      await tester.ensureVisible(skipBtn);
      await tester.tap(skipBtn);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Optional chips appear; all 6 wrap without overflow.
      expect(find.text('Reason (optional)'), findsOneWidget);
      for (final tag in kSkipReasons) {
        expect(find.text(tag), findsOneWidget);
      }

      // Select a reason chip, then dismiss; skip and reason remain.
      final tiredChip = find.text('Tired');
      await tester.ensureVisible(tiredChip);
      await tester.tap(tiredChip);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final dismissBtn = find.byTooltip('Dismiss reason');
      await tester.ensureVisible(dismissBtn);
      await tester.tap(dismissBtn);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Reason (optional)'), findsNothing);
      expect(find.text('Skipped for today'), findsOneWidget);
      expect(find.text('Reason: Tired'), findsOneWidget);

      // Navigate to History from Today: neutral monthly skip summary + day detail reason.
      final historyBtn = find.byTooltip('History');
      await tester.tap(historyBtn);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Skips this month: 1 - Tired 1'), findsOneWidget);

      final today = DateTime.now();
      final todayFinder = find.text('${today.day}').last;
      await tester.ensureVisible(todayFinder);
      await tester.tap(todayFinder);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Reason: Tired'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }

    // Undo on Today clears both the skip and the stored skipReason.
    final undoStore = _populatedStore();
    final todayKey = StreakCalculator.dateKey(DateTime.now());
    undoStore.data[dayOverridesStorageKey] = jsonEncode(
      DayOverrideCodec.toJsonMap({
        todayKey: const DaySlotOverrides(night: SlotOverride.skipSlot),
      }),
    );
    undoStore.data[dailyLogStorageKey] = jsonEncode({
      todayKey: const DailyLogRecord(skipReason: 'Travelling').toJson(),
    });
    await tester.pumpWidget(
      _wrapAtScale2(const DailyLogView(), undoStore),
    );
    await tester.pumpAndSettle();
    final undoBtn = find.text('Undo');
    await tester.ensureVisible(undoBtn);
    await tester.tap(undoBtn);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Skipped for today'), findsNothing);
    expect(find.text('Reason (optional)'), findsNothing);
    final rawLogs = undoStore.data[dailyLogStorageKey] as String?;
    final decodedLogs = rawLogs == null
        ? const <String, dynamic>{}
        : jsonDecode(rawLogs) as Map<String, dynamic>;
    expect(decodedLogs[todayKey]?['skipReason'], isNull);
  });

  testWidgets(
      'Product rating control and Shelf card rating wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final products = [
        SkinCareProduct(
          id: 1,
          name: 'Gentle Hydrating Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
          rating: 4,
        ),
        SkinCareProduct(
          id: 2,
          name: 'Barrier Moisturizer',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
        ),
      ];
      final store = _FakeKeyValueStore({
        productsStorageKey:
            jsonEncode(products.map((p) => p.toJson()).toList()),
      });

      // Shelf card renders 4/5 for rated product and nothing for unrated.
      await tester.pumpWidget(
        _wrapAtScale2(const TrackProductView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Gentle Hydrating Cleanser'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('4/5'), findsOneWidget);

      // Edit form rating control sets and clears rating without overflow.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _wrapAtScale2(
          Scaffold(body: AddProductBottomSheet(product: products.first)),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final ratingLabel = find.text('Rating (optional)');
      await tester.ensureVisible(ratingLabel);
      expect(ratingLabel, findsOneWidget);
      expect(find.text('4/5'), findsOneWidget);

      final rate5 = find.byTooltip('Rate 5 of 5');
      await tester.ensureVisible(rate5);
      await tester.tap(rate5);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('5/5'), findsOneWidget);

      final clearBtn = find.text('Clear');
      await tester.ensureVisible(clearBtn);
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('5/5'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Minimal mode simplifies Today (morning and night), big Done button marks slot done, and Reset to defaults turns it off at textScale 2.0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final notedProducts = [
      SkinCareProduct(
        id: 1,
        name: 'Gentle Hydrating Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.both,
        note: 'massage for 30s',
      ),
      SkinCareProduct(
        id: 2,
        name: 'Barrier Moisturizer',
        type: ProductType.moisturizer,
        useTime: UseTime.both,
        note: 'on damp skin',
      ),
      SkinCareProduct(
        id: 3,
        name: 'Daily Mineral Sunscreen SPF 50',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
        note: 'two fingers',
      ),
    ];

    for (final dark in [false, true]) {
      final store = _FakeKeyValueStore({
        productsStorageKey:
            jsonEncode(notedProducts.map((p) => p.toJson()).toList()),
        minimalModeStorageKey: true,
      });

      // Morning (< 15:00): only Morning shown; streak, notes, Night, extra cards hidden.
      final morningTime = DateTime(2026, 12, 6, 9, 0);
      await tester.pumpWidget(
        _wrapAtScale2(
          DailyLogView(now: () => morningTime),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Morning'), findsOneWidget);
      expect(find.text('Night'), findsNothing);
      expect(find.textContaining('Streak:'), findsNothing);
      expect(find.text('Skin feels irritated'), findsNothing);
      expect(find.text('massage for 30s'), findsNothing);
      expect(find.text('two fingers'), findsNothing);
      expect(find.text('Done'), findsOneWidget);

      // Tapping big Done marks Morning done.
      final doneBtn = find.text('Done');
      await tester.ensureVisible(doneBtn);
      await tester.tap(doneBtn);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Morning done'), findsOneWidget);

      // Night (>= 15:00): only Night shown; Morning hidden; Done marks Night done.
      await tester.pumpWidget(const SizedBox.shrink());
      final nightTime = DateTime(2026, 12, 6, 21, 0);
      await tester.pumpWidget(
        _wrapAtScale2(
          DailyLogView(now: () => nightTime),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Night'), findsOneWidget);
      expect(find.text('Morning'), findsNothing);
      expect(find.text('Done'), findsOneWidget);

      // Settings: Minimal mode is on; Reset to defaults turns it off.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _wrapAtScale2(const RemindersView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final minimalLabel = find.text('Minimal mode');
      await tester.ensureVisible(minimalLabel);
      await tester.pumpAndSettle();
      expect(minimalLabel, findsOneWidget);

      final resetBtn = find.text('Reset to defaults');
      await tester.ensureVisible(resetBtn);
      await tester.tap(resetBtn);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(store.data[minimalModeStorageKey], isFalse);

      // Minimal mode OFF restores full Today with both slots, streak, and notes.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _wrapAtScale2(
          DailyLogView(now: () => morningTime),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Morning'), findsOneWidget);
      expect(find.text('Night'), findsOneWidget);
      expect(find.textContaining('Streak:'), findsOneWidget);
      expect(find.text('massage for 30s'), findsNWidgets(2));
      expect(find.text('Skin feels irritated'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Step wait time field and Today timer row wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final products = [
        SkinCareProduct(
          id: 1,
          name: 'Gentle Hydrating Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
          waitMinutes: 1,
        ),
        SkinCareProduct(
          id: 2,
          name: 'Barrier Moisturizer',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
          waitMinutes: 2,
        ),
      ];
      final store = _FakeKeyValueStore({
        productsStorageKey:
            jsonEncode(products.map((p) => p.toJson()).toList()),
      });

      // Add/Edit form wait time control increments and decrements without overflow.
      await tester.pumpWidget(
        _wrapAtScale2(
          Scaffold(body: AddProductBottomSheet(product: products.first)),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final waitLabel = find.text('Wait time (optional)');
      await tester.ensureVisible(waitLabel);
      expect(waitLabel, findsOneWidget);
      expect(find.text('1 min'), findsOneWidget);

      final incBtn = find.byTooltip('Increase wait time');
      await tester.ensureVisible(incBtn);
      await tester.tap(incBtn);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('2 min'), findsOneWidget);

      final decBtn = find.byTooltip('Decrease wait time');
      await tester.ensureVisible(decBtn);
      await tester.tap(decBtn);
      await tester.tap(decBtn);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('None'), findsOneWidget);

      // Today step row starts timer, shows mm:ss + Cancel, replaces on second start, and finishes.
      await tester.pumpWidget(const SizedBox.shrink());
      var finishCalls = 0;
      await tester.pumpWidget(
        _wrapAtScale2(
          DailyLogView(
            now: () => DateTime(2026, 12, 7, 9, 0),
            onTimerFinished: () async {
              finishCalls++;
            },
          ),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final startButtons = find.text('Start timer');
      expect(startButtons, findsWidgets);
      await tester.ensureVisible(startButtons.first);
      await tester.tap(startButtons.first);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('01:00'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      // Advance 1 second -> 00:59
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('00:59'), findsOneWidget);

      // Cancel clears timer without vibrating
      final cancelBtn = find.text('Cancel');
      await tester.ensureVisible(cancelBtn);
      await tester.tap(cancelBtn);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Cancel'), findsNothing);
      expect(finishCalls, 0);

      // Start again and let it finish -> vibrates once
      await tester.ensureVisible(find.text('Start timer').first);
      await tester.tap(find.text('Start timer').first);
      await tester.pump();
      expect(find.text('01:00'), findsOneWidget);
      await tester.pump(const Duration(seconds: 60));
      expect(find.text('Cancel'), findsNothing);
      expect(finishCalls, 1);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Trying this product switch and Testing chip wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final products = [
        SkinCareProduct(
          id: 1,
          name: 'New Hydrating Serum',
          type: ProductType.serum,
          useTime: UseTime.both,
          testing: true,
        ),
        SkinCareProduct(
          id: 2,
          name: 'Barrier Moisturizer',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
        ),
      ];
      final store = _FakeKeyValueStore({
        productsStorageKey:
            jsonEncode(products.map((p) => p.toJson()).toList()),
      });

      // Shelf card renders Testing chip only for testing: true product.
      await tester.pumpWidget(
        _wrapAtScale2(const TrackProductView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('New Hydrating Serum'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Testing'), findsOneWidget);

      // Add/Edit form switch toggles cleanly without overflow.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _wrapAtScale2(
          Scaffold(body: AddProductBottomSheet(product: products.first)),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final tryingLabel = find.text('Trying this product');
      await tester.ensureVisible(tryingLabel);
      expect(tryingLabel, findsOneWidget);
      await tester.tap(tryingLabel);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Daily skin check-in chips on Today, hidden in Minimal mode, and shown in History day detail at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final today = DateTime.now();
    final todayKey = StreakCalculator.dateKey(today);

    for (final dark in [false, true]) {
      final store = _populatedStore();

      // Today shows "How is your skin today?" with all 6 tags; multi-select works.
      await tester.pumpWidget(
        _wrapAtScale2(const DailyLogView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final heading = find.text('How is your skin today?');
      await tester.ensureVisible(heading);
      expect(heading, findsOneWidget);

      final calmChip = find.text('Calm');
      await tester.ensureVisible(calmChip);
      await tester.tap(calmChip);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final dryChip = find.text('Dry');
      await tester.ensureVisible(dryChip);
      await tester.tap(dryChip);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // History day detail shows "Skin check-in: Calm, Dry" cleanly at 2.0x.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _wrapAtScale2(const HistoryView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final todayCell = find.text('${today.day}').first;
      await tester.ensureVisible(todayCell);
      await tester.tap(todayCell);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Skin check-in: Calm, Dry'), findsOneWidget);

      // Minimal mode hides the skin check-in card on Today.
      await tester.pumpWidget(const SizedBox.shrink());
      store.data[minimalModeStorageKey] = true;
      await tester.pumpWidget(
        _wrapAtScale2(
          DailyLogView(now: () => DateTime(today.year, today.month, today.day, 9, 0)),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('How is your skin today?'), findsNothing);

      // Turning Minimal mode off and tapping Clear removes check-in tags.
      await tester.pumpWidget(const SizedBox.shrink());
      store.data[minimalModeStorageKey] = false;
      await tester.pumpWidget(
        _wrapAtScale2(const DailyLogView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      final clearBtn = find.text('Clear');
      await tester.ensureVisible(clearBtn);
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final rawLogs = store.data[dailyLogStorageKey] as String?;
      final decodedLogs = rawLogs == null
          ? const <String, dynamic>{}
          : jsonDecode(rawLogs) as Map<String, dynamic>;
      expect(decodedLogs[todayKey]?['skinCheckIn'], isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Shelf status filter row, non-Active status chips, and Add/Edit Status chips wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final products = [
        SkinCareProduct(
          id: 1,
          name: 'Active Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
          status: ProductStatus.active,
        ),
        SkinCareProduct(
          id: 2,
          name: 'Finished Toner',
          type: ProductType.toner,
          useTime: UseTime.both,
          status: ProductStatus.finished,
        ),
        SkinCareProduct(
          id: 3,
          name: 'Paused Serum',
          type: ProductType.serum,
          useTime: UseTime.pm,
          status: ProductStatus.paused,
        ),
      ];
      final store = _FakeKeyValueStore({
        productsStorageKey:
            jsonEncode(products.map((p) => p.toJson()).toList()),
      });

      await tester.pumpWidget(
        _wrapAtScale2(const TrackProductView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final verticalScrollable = find.byType(Scrollable).first;

      // Filter chips present without overflow.
      await tester.scrollUntilVisible(
        find.widgetWithText(ChoiceChip, 'Finished'),
        150,
        scrollable: verticalScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Active'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Finished'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Paused'), findsOneWidget);

      // Filter to Finished -> only Finished Toner visible with its status chip.
      await tester.tap(find.widgetWithText(ChoiceChip, 'Finished'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Finished Toner'),
        200,
        scrollable: verticalScrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text('Finished Toner'), findsOneWidget);
      expect(find.text('Active Cleanser'), findsNothing);
      expect(find.text('Paused Serum'), findsNothing);

      // Filter to Paused -> only Paused Serum visible.
      await tester.scrollUntilVisible(
        find.widgetWithText(ChoiceChip, 'Paused'),
        -200,
        scrollable: verticalScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Paused'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Paused Serum'),
        200,
        scrollable: verticalScrollable,
      );
      expect(find.text('Paused Serum'), findsOneWidget);
      expect(find.text('Finished Toner'), findsNothing);

      // Filter to Active -> only Active Cleanser visible.
      await tester.scrollUntilVisible(
        find.widgetWithText(ChoiceChip, 'Active'),
        -200,
        scrollable: verticalScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Active'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Active Cleanser'),
        200,
        scrollable: verticalScrollable,
      );
      expect(find.text('Active Cleanser'), findsOneWidget);
      expect(find.text('Paused Serum'), findsNothing);

      // Add/Edit form Status selector wraps cleanly at 2.0x.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _wrapAtScale2(
          Scaffold(body: AddProductBottomSheet(product: products.first)),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final statusLabel = find.text('Status');
      await tester.ensureVisible(statusLabel);
      expect(statusLabel, findsOneWidget);
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Paused'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Paused'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Price, Purchased on fields, Shelf price/date display, and Currency label setting wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final products = [
        SkinCareProduct(
          id: 1,
          name: 'Hydrating Serum',
          type: ProductType.serum,
          useTime: UseTime.both,
          priceCents: 4990,
          purchasedOn: DateTime(2026, 11, 15),
        ),
      ];
      final store = _FakeKeyValueStore({
        productsStorageKey:
            jsonEncode(products.map((p) => p.toJson()).toList()),
      });

      // Shelf card renders secondary price and purchase date cleanly at 2.0x.
      await tester.pumpWidget(
        _wrapAtScale2(const TrackProductView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.scrollUntilVisible(
        find.text('RM 49.90'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('RM 49.90'), findsOneWidget);
      expect(find.textContaining('15, Nov 2026'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Add/Edit form shows Price (optional) and Purchased on (optional) and validates invalid price.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _wrapAtScale2(
          Scaffold(body: AddProductBottomSheet(product: products.first)),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final priceLabel = find.text('Price (optional)');
      await tester.ensureVisible(priceLabel);
      expect(priceLabel, findsOneWidget);
      expect(find.text('49.90'), findsOneWidget);

      final purchasedLabel = find.text('Purchased on (optional)');
      await tester.ensureVisible(purchasedLabel);
      expect(purchasedLabel, findsOneWidget);

      // Entering invalid price shows validation message without crashing/overflow.
      final priceField = find.widgetWithText(TextFormField, '49.90');
      await tester.ensureVisible(priceField);
      await tester.enterText(priceField, 'abc');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid price (e.g. 49.90)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Settings Currency label row + dialog work at 2.0x without overflow.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _wrapAtScale2(const RemindersView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.scrollUntilVisible(
        find.text('Currency label'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Shown on Shelf prices: RM'), findsOneWidget);

      await tester.tap(find.text('Currency label'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final dialogField = find.widgetWithText(TextFormField, 'RM');
      await tester.enterText(dialogField, 'USD');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Save'),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Shown on Shelf prices: USD'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'AvoidListView screen, Clear confirmation, and product form avoid match line wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final store = _FakeKeyValueStore();

      // 1. AvoidListView: add, duplicate rejection, clear with confirmation.
      await tester.pumpWidget(
        _wrapAtScale2(const AvoidListView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Ingredients to avoid'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'Fragrance');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Fragrance'), findsOneWidget);
      expect(find.text('1 of 20'), findsOneWidget);

      // Duplicate entry rejected case-insensitively.
      await tester.enterText(find.byType(TextFormField).first, 'fragrance');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Already on your avoid list.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. AddProductBottomSheet shows match line for name/note and still allows Save.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _wrapAtScale2(
          const Scaffold(body: AddProductBottomSheet()),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final nameField = find.byType(TextFormField).first;
      await tester.enterText(nameField, 'Rose Fragrance Toner');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Matches your avoid list: Fragrance'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Matches your avoid list: Fragrance'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Saving is never blocked by an avoid-list match.
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final savedProducts =
          jsonDecode(store.data[productsStorageKey] as String) as List;
      expect(savedProducts.length, 1);
      expect((savedProducts.single as Map)['name'], 'Rose Fragrance Toner');

      // 3. Back on AvoidListView: Clear avoid list requires confirmation.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _wrapAtScale2(const AvoidListView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Clear avoid list'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Clear avoid list'));
      await tester.pumpAndSettle();
      expect(find.text('Clear avoid list?'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Cancel keeps list.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Fragrance'), findsOneWidget);

      // Confirm clears list.
      await tester.tap(find.text('Clear avoid list'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(find.text('No ingredients added yet.'), findsOneWidget);
      expect(store.data.containsKey(avoidListStorageKey), isFalse);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Active concentration field and Shelf card display wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final product = SkinCareProduct(
        id: 701,
        name: 'Retinol Night Serum',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
        concentration: '0.5%',
      );
      final store = _FakeKeyValueStore({
        productsStorageKey: jsonEncode([product.toJson()]),
      });

      await tester.pumpWidget(
        _wrapAtScale2(const TrackProductView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('0.5%'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('0.5%'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _wrapAtScale2(
          Scaffold(body: AddProductBottomSheet(product: product)),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Active concentration (optional)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Active concentration (optional)'), findsOneWidget);
      expect(find.text('0.5%'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'History Monthly report card expands and wraps cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final todayKey = StreakCalculator.dateKey(now);

    for (final dark in [false, true]) {
      final cleanser = SkinCareProduct(
        id: 801,
        name: 'Gentle Cleanser',
        type: ProductType.cleanser,
        expiryDate: now.add(const Duration(days: 10)),
      );
      final store = _FakeKeyValueStore({
        productsStorageKey: jsonEncode([cleanser.toJson()]),
        dailyLogStorageKey: jsonEncode({
          todayKey: DailyLogRecord(
            amCheckedIds: const {801},
            pmCheckedIds: const {801},
            done: true,
          ).toJson(),
        }),
      });

      await tester.pumpWidget(
        _wrapAtScale2(const HistoryView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('Monthly report'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.textContaining('Monthly report'));
      await tester.pumpAndSettle();

      expect(find.text('Morning & Night'), findsOneWidget);
      expect(find.text('By weekday (done / tracked)'), findsOneWidget);
      expect(find.text('Most used products'), findsOneWidget);
      expect(find.text('Upcoming expiries (next 30 days)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'IngredientGuideView search and personal notes wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final store = _FakeKeyValueStore({
        ingredientNotesStorageKey: jsonEncode({
          'retinol': 'Use pea-sized amount on dry skin.',
        }),
      });

      await tester.pumpWidget(
        _wrapAtScale2(const IngredientGuideView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ingredient guide'), findsOneWidget);
      expect(find.text('Retinol'), findsOneWidget);
      expect(
        find.text('Your note: Use pea-sized amount on dry skin.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.enterText(find.byType(TextFormField).first, 'SPF');
      await tester.pumpAndSettle();
      expect(find.text('Sunscreen'), findsOneWidget);
      expect(find.text('Retinol'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Shelf Routine gaps card expands and wraps cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final retinol = SkinCareProduct(
        id: 901,
        name: 'Retinol Night Treatment',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
      );
      final store = _FakeKeyValueStore({
        productsStorageKey: jsonEncode([retinol.toJson()]),
      });

      await tester.pumpWidget(
        _wrapAtScale2(const TrackProductView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(find.text('Routine gaps (3)'), findsOneWidget);

      await tester.tap(find.text('Routine gaps (3)'));
      await tester.pumpAndSettle();

      expect(find.text('Add a daily sunscreen'), findsOneWidget);
      expect(find.text('No cleanser on your shelf'), findsOneWidget);
      expect(find.text('No moisturizer on your shelf'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Today Tonight decision card and alternatives wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final monday = DateTime(2026, 12, 7, 19, 0);

    for (final dark in [false, true]) {
      final pausedCleanser = SkinCareProduct(
        id: 911,
        name: 'Paused Cleanser',
        type: ProductType.cleanser,
        status: ProductStatus.paused,
      );
      final backupCleanser = SkinCareProduct(
        id: 912,
        name: 'Backup Cleanser',
        type: ProductType.cleanser,
      );
      final retinol = SkinCareProduct(
        id: 913,
        name: 'Retinol Night',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
      );
      final store = _FakeKeyValueStore({
        productsStorageKey: jsonEncode([
          pausedCleanser.toJson(),
          backupCleanser.toJson(),
          retinol.toJson(),
        ]),
      });

      await tester.pumpWidget(
        _wrapAtScale2(
          DailyLogView(now: () => monday),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tonight: Retinol night'), findsOneWidget);
      expect(
        find.textContaining('Paused Cleanser is paused — try Backup Cleanser'),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Settings follow-up nudge, sunscreen reapply, and evening streak check-in wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final store = _FakeKeyValueStore();

      await tester.pumpWidget(
        _wrapAtScale2(const RemindersView(), store, dark: dark),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Follow-up nudge'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Follow-up nudge'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Sunscreen reapply'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Sunscreen reapply'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Evening streak check-in'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Evening streak check-in'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Settings Weekend times and Quiet hours cards wrap cleanly when enabled at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      const settings = ReminderSettings(
        weekendTimesEnabled: true,
        quietHoursEnabled: true,
      );
      final store = _FakeKeyValueStore({
        reminderSettingsStorageKey: jsonEncode(settings.toJson()),
      });

      await tester.pumpWidget(
        _wrapAtScale2(const RemindersView(), store, dark: dark),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Weekend times'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Weekend times'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Quiet hours'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Quiet hours'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Shelf PAO label and DiagnosticLogsView wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(AppLogger.clearEntries);

    AppLogger.clearEntries();
    AppLogger.logWarning('Sample warning entry', tag: 'Test');

    for (final dark in [false, true]) {
      final product = SkinCareProduct(
        id: 951,
        name: 'PAO Serum',
        type: ProductType.serum,
        paoMonths: 12,
      );
      final store = _FakeKeyValueStore({
        productsStorageKey: jsonEncode([product.toJson()]),
      });

      await tester.pumpWidget(
        _wrapAtScale2(const TrackProductView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('PAO Serum'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('12M', findRichText: true),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());

      await tester.pumpWidget(
        _wrapAtScale2(const DiagnosticLogsView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(find.text('Diagnostic logs'), findsOneWidget);
      expect(find.text('Sample warning entry'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'WishlistCheckerView, TravelModeView, and RoutineTemplatesView wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final cleanser = SkinCareProduct(
        id: 950,
        name: 'Travel Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.both,
        volumeMl: 120,
      );
      final store = _FakeKeyValueStore({
        productsStorageKey: jsonEncode([cleanser.toJson()]),
      });

      await tester.pumpWidget(
        _wrapAtScale2(const WishlistCheckerView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(find.text('Buy checker & wishlist'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());

      await tester.pumpWidget(
        _wrapAtScale2(const TravelModeView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(find.text('Travel mode'), findsOneWidget);
      expect(find.text('>100 ml'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());

      await tester.pumpWidget(
        _wrapAtScale2(const RoutineTemplatesView(), store, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(find.text('Routine templates'), findsOneWidget);
      expect(find.text('Minimal 3-step'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'RoutineView Body & targeted zones card wraps cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final faceRetinol = SkinCareProduct(
        id: 960,
        name: 'Face Retinol',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
        zone: BodyZone.face,
      );
      final neckRetinol = SkinCareProduct(
        id: 961,
        name: 'Neck Retinol Cream',
        type: ProductType.moisturizer,
        useTime: UseTime.pm,
        actives: {ActiveIngredient.retinol},
        zone: BodyZone.neckChest,
      );
      final store = _FakeKeyValueStore({
        productsStorageKey:
            jsonEncode([faceRetinol.toJson(), neckRetinol.toJson()]),
      });

      await tester.pumpWidget(
        _wrapAtScale2(const RoutineView(), store, dark: dark),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Body & targeted zones'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Body & targeted zones'), findsOneWidget);
      expect(find.text('Neck & chest'), findsOneWidget);
      expect(find.textContaining('Cross-zone:'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Shelf Empties badge and Empty quick-action sheet wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final product = SkinCareProduct(
        id: 962,
        name: 'Barrier Serum',
        type: ProductType.serum,
        emptyCount: 2,
      );
      final store = _FakeKeyValueStore({
        productsStorageKey: jsonEncode([product.toJson()]),
      });

      await tester.pumpWidget(
        _wrapAtScale2(const TrackProductView(), store, dark: dark),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Barrier Serum'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Empties: 2'), findsOneWidget);

      await tester.ensureVisible(find.byTooltip('Product options'));
      await tester.tap(find.byTooltip('Product options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Empty...'));
      await tester.pumpAndSettle();

      expect(find.text('Finished "Barrier Serum"?'), findsOneWidget);
      expect(find.text('Empties recorded so far: 2'), findsOneWidget);
      expect(find.text('Mark finished (+1 empty)'), findsOneWidget);
      expect(find.text('Swap in unopened spare (+1 empty)'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Mark finished (+1 empty)'));
      await tester.pumpAndSettle();
      expect(find.text('Empties: 3'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'AddProductBottomSheet ProductCatalog autocomplete wraps cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final store = _FakeKeyValueStore();
      await tester.pumpWidget(
        _wrapAtScale2(
          const Scaffold(body: AddProductBottomSheet()),
          store,
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'cerave');
      await tester.pumpAndSettle();

      expect(find.text('CeraVe Hydrating Facial Cleanser'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'SkinDiaryView empty, populated, and New diary entry sheet wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final emptyStore = _FakeKeyValueStore();
      await tester.pumpWidget(
        _wrapAtScale2(const SkinDiaryView(), emptyStore, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(find.text('No diary entries yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());

      final entry = SkinDiaryEntry(
        id: 'diary_1',
        date: DateTime(2026, 12, 9),
        zones: const ['Full face', 'Cheeks'],
        note: 'Skin felt calm after rest night.',
      );
      final populatedStore = _FakeKeyValueStore({
        skinDiaryStorageKey: jsonEncode([entry.toJson()]),
      });
      await tester.pumpWidget(
        _wrapAtScale2(const SkinDiaryView(), populatedStore, dark: dark),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cheeks'), findsOneWidget);
      expect(find.text('Skin felt calm after rest night.'), findsOneWidget);

      await tester.tap(find.byTooltip('Add diary entry'));
      await tester.pumpAndSettle();
      expect(find.text('New diary entry'), findsOneWidget);
      expect(find.text('Add photo'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'HistoryView Check-in patterns card wraps cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final now = DateTime.now();
      final todayKey = StreakCalculator.dateKey(now);
      final cleanser = SkinCareProduct(
        id: 963,
        name: 'Gentle Cleanser',
        type: ProductType.cleanser,
      );
      const log = DailyLogRecord(
        amCheckedIds: {963},
        skinCheckIn: {'Calm'},
      );
      final store = _FakeKeyValueStore({
        productsStorageKey: jsonEncode([cleanser.toJson()]),
        dailyLogStorageKey: jsonEncode({todayKey: log.toJson()}),
      });

      await tester.pumpWidget(
        _wrapAtScale2(const HistoryView(), store, dark: dark),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Check-in patterns'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Check-in patterns'));
      await tester.pumpAndSettle();

      expect(find.text('Preceding window:'), findsOneWidget);
      expect(find.textContaining('Observation, not proof'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Settings Appearance AMOLED and AccentPalette chips wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final store = _FakeKeyValueStore();
      await tester.pumpWidget(
        _wrapAtScale2(const RemindersView(), store, dark: dark),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Pure-black AMOLED dark mode'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Pure-black AMOLED dark mode'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Accent color'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Accent color'), findsOneWidget);
      for (final accent in AccentPalette.values) {
        expect(find.text(accent.label), findsOneWidget);
      }
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'OnboardingWizardView wraps cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final store = _FakeKeyValueStore();
      await tester.pumpWidget(
        _wrapAtScale2(const OnboardingWizardView(), store, dark: dark),
      );
      await tester.pumpAndSettle();

      expect(find.text('Welcome to AM/PM'), findsOneWidget);
      await tester.ensureVisible(
        find.text('Enable Morning & Night reminders'),
      );
      await tester.tap(find.text('Enable Morning & Night reminders'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Morning:'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'Settings Online features switch wraps cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final store = _FakeKeyValueStore();
      await tester.pumpWidget(
        _wrapAtScale2(const RemindersView(), store, dark: dark),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.textContaining('Only text you type into a lookup is sent'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Online features'), findsAtLeastNWidgets(1));
      expect(
        find.textContaining('Only text you type into a lookup is sent'),
        findsOneWidget,
      );

      // Toggle OFF and verify the short offline note wraps cleanly too.
      await tester.tap(
        find.textContaining('Only text you type into a lookup is sent'),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Online lookup is hidden while this is off.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
      'OnlineLookupSheet results, empty, and offline states wrap cleanly at textScale 2.0 in light and dark mode',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final dark in [false, true]) {
      final store = _FakeKeyValueStore();
      var mode = 'results';
      final fakeClient = _InlineFakeHttpClient((_) async {
        if (mode == 'offline') {
          throw const NetworkException(NetworkErrorKind.offline, 'offline');
        }
        if (mode == 'empty') {
          return {'products': <dynamic>[]};
        }
        return {
          'products': [
            {
              'product_name': 'Low pH Good Morning Gel Cleanser',
              'brands': 'COSRX',
              'ingredients_text_en': 'Water, Cocamidopropyl Betaine, Betaine Salicylate',
            },
          ],
        };
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionManagerProvider
                .overrideWithValue(SessionManager(store: store)),
            httpJsonClientProvider.overrideWithValue(fakeClient),
          ],
          child: MaterialApp(
            theme: dark ? AmPmTheme.darkTheme : AmPmTheme.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: const Scaffold(
              body: OnlineLookupSheet(initialQuery: 'cosrx'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Results state
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();
      expect(find.text('COSRX'), findsOneWidget);
      expect(find.text('Low pH Good Morning Gel Cleanser'), findsOneWidget);
      expect(find.text('Source: Open Beauty Facts'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Empty state
      mode = 'empty';
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No matching products found'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Offline error state
      mode = 'offline';
      await tester.tap(find.widgetWithText(FilledButton, 'Search'));
      await tester.pumpAndSettle();
      expect(
        find.text('No connection. You can still add the product by hand.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}

class _InlineFakeHttpClient implements HttpJsonClient {
  final Future<Object?> Function(Uri uri) _handler;
  _InlineFakeHttpClient(this._handler);

  @override
  Future<Object?> getJson(
    Uri uri, {
    Map<String, String>? headers,
    Duration? timeout,
  }) =>
      _handler(uri);

  @override
  Future<Object?> postJson(
    Uri uri, {
    required Map<String, Object?> body,
    Map<String, String>? headers,
    Duration? timeout,
  }) =>
      throw UnimplementedError();
}
