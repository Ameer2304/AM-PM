import 'package:am_pm/features/widget/data/home_widget_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.example.am_pm/widget');

  tearDown(() {
    HomeWidgetService.isAndroidOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('HomeWidgetService.addExpiryToCalendar (AMPM-075)', () {
    test('invokes addExpiryToCalendar with all-day UTC bounds and title', () async {
      HomeWidgetService.isAndroidOverride = true;
      MethodCall? captured;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        captured = call;
        return true;
      });

      final opened = await HomeWidgetService.instance.addExpiryToCalendar(
        productName: 'Retinol Serum',
        expiryDate: DateTime(2026, 12, 20, 18, 45),
      );

      expect(opened, isTrue);
      expect(captured, isNotNull);
      expect(captured!.method, 'addExpiryToCalendar');
      final args = captured!.arguments as Map<Object?, Object?>;
      expect(args['title'], 'Retinol Serum expires');
      expect(
        args['description'],
        'Skincare product expiry date tracked in AM/PM.',
      );
      final expectedStart = DateTime.utc(2026, 12, 20).millisecondsSinceEpoch;
      final expectedEnd = DateTime.utc(2026, 12, 21).millisecondsSinceEpoch;
      expect(args['beginMillis'], expectedStart);
      expect(args['endMillis'], expectedEnd);
    });

    test('returns false on platform error, false result, or non-Android host', () async {
      HomeWidgetService.isAndroidOverride = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => false);
      expect(
        await HomeWidgetService.instance.addExpiryToCalendar(
          productName: 'Serum',
          expiryDate: DateTime(2026, 12, 20),
        ),
        isFalse,
      );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'NO_CALENDAR');
      });
      expect(
        await HomeWidgetService.instance.addExpiryToCalendar(
          productName: 'Serum',
          expiryDate: DateTime(2026, 12, 20),
        ),
        isFalse,
      );

      var invoked = false;
      HomeWidgetService.isAndroidOverride = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        invoked = true;
        return true;
      });
      expect(
        await HomeWidgetService.instance.addExpiryToCalendar(
          productName: 'Serum',
          expiryDate: DateTime(2026, 12, 20),
        ),
        isFalse,
      );
      expect(invoked, isFalse);
    });
  });
}
