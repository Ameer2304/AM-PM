import 'dart:convert';

import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SkinCareProduct photoPath and emptyCount (AMPM-017)', () {
    test('normalizes photoPath, validates emptyCount, and omits defaults in JSON', () {
      final clean = SkinCareProduct(
        id: 1,
        name: 'Cleanser',
        photoPath: '   ',
      );
      expect(clean.photoPath, isNull);
      expect(clean.emptyCount, 0);
      expect(clean.toJson().containsKey('photoPath'), isFalse);
      expect(clean.toJson().containsKey('emptyCount'), isFalse);

      final populated = SkinCareProduct(
        id: 2,
        name: 'Moisturizer',
        photoPath: '  /data/user/0/photo.jpg  ',
        emptyCount: 3,
      );
      expect(populated.photoPath, '/data/user/0/photo.jpg');
      expect(populated.emptyCount, 3);
      expect(populated.toJson()['photoPath'], '/data/user/0/photo.jpg');
      expect(populated.toJson()['emptyCount'], 3);

      final cleared = populated.copyWith(clearPhotoPath: true, emptyCount: 4);
      expect(cleared.photoPath, isNull);
      expect(cleared.emptyCount, 4);

      expect(
        () => SkinCareProduct(id: 3, name: 'Bad', emptyCount: -1),
        throwsArgumentError,
      );
      expect(
        () => SkinCareProduct(
          id: 4,
          name: 'Bad',
          emptyCount: SkinCareProduct.maxEmptyCount + 1,
        ),
        throwsArgumentError,
      );
    });

    test('lenient parsers fall back safely on invalid stored types/ranges', () {
      expect(SkinCareProduct.parseEmptyCountLenient(-1), 0);
      expect(SkinCareProduct.parseEmptyCountLenient(1000), 0);
      expect(SkinCareProduct.parseEmptyCountLenient('2'), 0);
      expect(SkinCareProduct.parseEmptyCountLenient(5), 5);

      expect(SkinCareProduct.parsePhotoPathLenient(123), isNull);
      expect(SkinCareProduct.parsePhotoPathLenient('  '), isNull);
      expect(SkinCareProduct.parsePhotoPathLenient(' /tmp/a.png '), '/tmp/a.png');
    });

    test('BackupCodec round-trips and validates photoPath and emptyCount', () {
      final product = SkinCareProduct(
        id: 10,
        name: 'Serum',
        photoPath: '/local/serum.jpg',
        emptyCount: 2,
      );
      final encoded = BackupCodec.encode(
        BackupData(
          exportedAt: DateTime(2026, 12, 9),
          products: [product],
          dailyLogs: const {},
          reminderSettings: const ReminderSettings(),
          themeMode: 'system',
        ),
      );

      final ok = BackupCodec.decode(encoded);
      expect(ok, isA<BackupDecodeSuccess>());
      final decoded = (ok as BackupDecodeSuccess).data.products.single;
      expect(decoded.photoPath, '/local/serum.jpg');
      expect(decoded.emptyCount, 2);

      final badEmpty = jsonDecode(encoded) as Map<String, dynamic>;
      ((badEmpty['data'] as Map<String, dynamic>)['products'] as List)
          .first['emptyCount'] = 1000;
      final badEmptyRes = BackupCodec.decode(jsonEncode(badEmpty));
      expect(badEmptyRes, isA<BackupDecodeError>());
      expect(
        (badEmptyRes as BackupDecodeError).failure.type,
        BackupDecodeFailureType.invalidProduct,
      );

      final badPhoto = jsonDecode(encoded) as Map<String, dynamic>;
      ((badPhoto['data'] as Map<String, dynamic>)['products'] as List)
          .first['photoPath'] = '   ';
      final badPhotoRes = BackupCodec.decode(jsonEncode(badPhoto));
      expect(badPhotoRes, isA<BackupDecodeError>());
      expect(
        (badPhotoRes as BackupDecodeError).failure.type,
        BackupDecodeFailureType.invalidProduct,
      );
    });
  });
}
