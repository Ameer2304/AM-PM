import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

void main() {
  group('Weekday pinning and step order locks (AMPM-052)', () {
    test('pins product strictly to chosen weekdays', () {
      final cleanser = SkinCareProduct(
        id: 1,
        name: 'Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.both,
      );
      final pinnedSerum = SkinCareProduct(
        id: 2,
        name: 'Pinned Serum',
        type: ProductType.serum,
        useTime: UseTime.am,
        pinnedWeekdays: const {DateTime.monday, DateTime.wednesday},
      );

      final plan = RoutinePlanner.generate([cleanser, pinnedSerum]);

      expect(
        plan.days[DateTime.monday]!.am.any((s) => s.product.id == 2),
        isTrue,
      );
      expect(
        plan.days[DateTime.wednesday]!.am.any((s) => s.product.id == 2),
        isTrue,
      );
      expect(
        plan.days[DateTime.tuesday]!.am.any((s) => s.product.id == 2),
        isFalse,
      );
    });

    test('respects stepOrderLock while keeping sunscreen last in AM', () {
      final cleanser = SkinCareProduct(
        id: 1,
        name: 'Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.am,
      );
      final serum = SkinCareProduct(
        id: 2,
        name: 'Serum First',
        type: ProductType.serum,
        useTime: UseTime.am,
        stepOrderLock: 1,
      );
      final sunscreen = SkinCareProduct(
        id: 3,
        name: 'SPF',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
        stepOrderLock: 1,
      );

      final plan = RoutinePlanner.generate([cleanser, serum, sunscreen]);
      final amNames =
          plan.days[DateTime.monday]!.am.map((s) => s.product.name).toList();

      expect(amNames.first, 'Serum First');
      expect(amNames.last, 'SPF');
    });

    test('never places pinned Retinol and AHA on the same night', () {
      final retinol = SkinCareProduct(
        id: 1,
        name: 'Retinol',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: const {ActiveIngredient.retinol},
        pinnedWeekdays: const {DateTime.monday},
      );
      final aha = SkinCareProduct(
        id: 2,
        name: 'AHA',
        type: ProductType.toner,
        useTime: UseTime.pm,
        actives: const {ActiveIngredient.aha},
        pinnedWeekdays: const {DateTime.monday},
      );

      final plan = RoutinePlanner.generate([retinol, aha]);
      final monPm = plan.days[DateTime.monday]!.pm;
      final hasRetinol =
          monPm.any((s) => s.product.actives.contains(ActiveIngredient.retinol));
      final hasAha =
          monPm.any((s) => s.product.actives.contains(ActiveIngredient.aha));

      expect(hasRetinol && hasAha, isFalse);
    });

    test('JSON and BackupCodec validate pinnedWeekdays and stepOrderLock', () {
      final product = SkinCareProduct(
        id: 10,
        name: 'Locked Serum',
        type: ProductType.serum,
        useTime: UseTime.pm,
        pinnedWeekdays: const {DateTime.friday, DateTime.monday},
        stepOrderLock: 2,
      );
      final decoded = SkinCareProduct.fromJson(product.toJson());
      expect(decoded.pinnedWeekdays, {DateTime.monday, DateTime.friday});
      expect(decoded.stepOrderLock, 2);

      final badLock = BackupCodec.decode(
        '{"schemaVersion":1,"exportedAt":"2026-12-07T00:00:00Z","appVersion":"1.16.0","data":{"products":[{"id":1,"name":"X","type":"serum","useTime":"am","actives":[],"stepOrderLock":99}],"dailyLogs":{},"reminders":{"morningEnabled":false,"nightEnabled":false,"morningTime":{"hour":7,"minute":30},"nightTime":{"hour":21,"minute":30}}}}',
      );
      expect(badLock, isA<BackupDecodeError>());
    });
  });
}
