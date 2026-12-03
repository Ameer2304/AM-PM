import 'dart:convert';

import 'package:am_pm/cores/cores.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/daily_log/presentation/daily_log_view.dart';
import 'package:am_pm/features/daily_log/presentation/history_view.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/presentation/views/reminders_view.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/presentation/notifiers/skin_product_notifier.dart';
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

Widget _wrapAtScale2(Widget child, _FakeKeyValueStore store) {
  return ProviderScope(
    overrides: [
      sessionManagerProvider.overrideWithValue(SessionManager(store: store)),
      notificationServiceProvider
          .overrideWithValue(_FakeNotificationService()),
    ],
    child: MaterialApp(
      navigatorKey: navigatorKey,
      theme: AmPmTheme.lightTheme,
      home: child,
      builder: (context, widget) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: const TextScaler.linear(2.0)),
          child: widget!,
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

void main() {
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
    expect(find.text('Backup'), findsOneWidget);

    final irritationRow = find.text('Skin feels irritated');
    await tester.ensureVisible(irritationRow);
    await tester.tap(irritationRow);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('How strong is the irritation?'), findsOneWidget);
  });
}
