import 'dart:convert';

import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AMPM-008 SkinCareProduct stored PAO months', () {
    test('omits paoMonths in JSON when null and round-trips when set', () {
      final withoutPao = SkinCareProduct(id: 1, name: 'Cleanser');
      expect(withoutPao.toJson().containsKey('paoMonths'), isFalse);

      final withPao = SkinCareProduct(
        id: 2,
        name: 'Serum',
        openedDate: DateTime(2026, 1, 31),
        paoMonths: 6,
      );
      expect(withPao.toJson()['paoMonths'], 6);
      expect(withPao.effectiveExpiryDate, DateTime(2026, 7, 31));

      final restored = SkinCareProduct.fromJson(withPao.toJson());
      expect(restored.paoMonths, 6);
    });

    test('validates bounds on constructor and parses leniently from local JSON', () {
      expect(
        () => SkinCareProduct(id: 1, name: 'Bad', paoMonths: 0),
        throwsArgumentError,
      );
      expect(
        () => SkinCareProduct(id: 1, name: 'Bad', paoMonths: 61),
        throwsArgumentError,
      );

      final lenient = SkinCareProduct.fromJson({
        'id': 3,
        'name': 'Legacy',
        'type': 'serum',
        'useTime': 'both',
        'actives': <String>[],
        'paoMonths': 999,
      });
      expect(lenient.paoMonths, isNull);
    });

    test('BackupCodec round-trips valid paoMonths and rejects invalid values', () {
      final product = SkinCareProduct(
        id: 10,
        name: 'Moisturizer',
        paoMonths: 12,
      );
      final encoded = BackupCodec.encode(
        BackupData(
          exportedAt: DateTime(2026, 12, 7, 10, 0),
          appVersion: '1.16.0',
          products: [product],
          dailyLogs: const {},
          reminderSettings: const ReminderSettings(),
          themeMode: 'system',
        ),
      );
      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      expect(
        (decoded as BackupDecodeSuccess).data.products.first.paoMonths,
        12,
      );

      final raw = jsonDecode(encoded) as Map<String, dynamic>;
      final list = (raw['data'] as Map<String, dynamic>)['products'] as List;
      (list.first as Map<String, dynamic>)['paoMonths'] = 0;
      expect(BackupCodec.decode(jsonEncode(raw)), isA<BackupDecodeError>());
    });
  });
}
