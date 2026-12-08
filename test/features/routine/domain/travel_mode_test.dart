import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/routine/domain/travel_mode.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

void main() {
  group('TravelMode and product volumeMl (AMPM-067)', () {
    test('filters day routine to essentials and checks carry-on limits', () {
      final products = [
        SkinCareProduct(
          id: 1,
          name: 'Big Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
          volumeMl: 150,
        ),
        SkinCareProduct(
          id: 2,
          name: 'Retinol Serum',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: const {ActiveIngredient.retinol},
          volumeMl: 30,
        ),
        SkinCareProduct(
          id: 3,
          name: 'Mini Moisturizer',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
          volumeMl: 50,
        ),
        SkinCareProduct(
          id: 4,
          name: 'Daily SPF',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];

      final plan = RoutinePlanner.generate(products);
      final lighter = TravelMode.buildLighterRoutine(plan.days[DateTime.monday]!);
      expect(lighter.pmLabel, 'Travel night');
      expect(
        lighter.pm.every((s) => TravelMode.essentialTypes.contains(s.type)),
        isTrue,
      );
      expect(lighter.pm.any((s) => s.product.id == 2), isFalse);

      final packing = TravelMode.buildPackingChecklist(products);
      expect(packing.items.length, 3);
      expect(packing.knownTotalMl, 200);
      expect(packing.unknownVolumeCount, 1);
      expect(packing.oversizedCount, 1);
      expect(packing.exceedsCarryOnBagLimit, isFalse);
    });

    test('TravelMode date range and JSON round-trip', () {
      final mode = TravelMode(
        startDate: DateTime(2026, 12, 10),
        endDate: DateTime(2026, 12, 14),
      );
      expect(mode.isActiveOn(DateTime(2026, 12, 9)), isFalse);
      expect(mode.isActiveOn(DateTime(2026, 12, 10)), isTrue);
      expect(mode.isActiveOn(DateTime(2026, 12, 14)), isTrue);
      expect(mode.isExpiredOn(DateTime(2026, 12, 15)), isTrue);

      final decoded = TravelMode.tryFromJson(mode.toJson());
      expect(decoded, isNotNull);
      expect(decoded!.startDate, DateTime(2026, 12, 10));
      expect(decoded.endDate, DateTime(2026, 12, 14));
    });

    test('BackupCodec rejects invalid volumeMl', () {
      final bad = BackupCodec.decode(
        '{"schemaVersion":1,"exportedAt":"2026-12-08T00:00:00Z","appVersion":"1.16.0","data":{"products":[{"id":1,"name":"X","type":"cleanser","useTime":"am","actives":[],"volumeMl":5000}],"dailyLogs":{},"reminders":{"morningEnabled":false,"nightEnabled":false,"morningTime":{"hour":7,"minute":30},"nightTime":{"hour":21,"minute":30}}}}',
      );
      expect(bad, isA<BackupDecodeError>());
    });
  });
}
