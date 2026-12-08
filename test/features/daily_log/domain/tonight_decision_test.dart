import 'package:am_pm/features/daily_log/domain/tonight_decision.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Monday 2026-12-07 -> Retinol night under default config.
  final monday = DateTime(2026, 12, 7);

  SkinCareProduct prod({
    required int id,
    required String name,
    required ProductType type,
    UseTime useTime = UseTime.both,
    Set<ActiveIngredient> actives = const {},
    ProductStatus status = ProductStatus.active,
    DateTime? expiryDate,
  }) =>
      SkinCareProduct(
        id: id,
        name: name,
        type: type,
        useTime: useTime,
        actives: actives,
        status: status,
        expiryDate: expiryDate,
      );

  group('TonightDecisionBuilder', () {
    test('explains scheduled retinol night and steps', () {
      final shelf = [
        prod(id: 1, name: 'Gentle Cleanser', type: ProductType.cleanser),
        prod(
          id: 2,
          name: 'Retinol Night',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
        prod(id: 3, name: 'Barrier Cream', type: ProductType.moisturizer),
      ];
      final plan = RoutinePlanner.generate(shelf, today: monday);
      final planned = plan.forDate(monday);

      final decision = TonightDecisionBuilder.build(
        plannedDay: planned,
        effectiveDay: planned,
        shelf: shelf,
        today: monday,
      );

      expect(decision.headline, 'Tonight: Retinol night');
      expect(
        decision.summary,
        '3 steps: Gentle Cleanser -> Retinol Night -> Barrier Cream',
      );
      expect(
        decision.reasons.first,
        contains('Scheduled retinol night'),
      );
    });

    test('explains skipped night as streak-neutral', () {
      final shelf = [
        prod(id: 1, name: 'Gentle Cleanser', type: ProductType.cleanser),
      ];
      final plan = RoutinePlanner.generate(shelf, today: monday);
      final planned = plan.forDate(monday);
      const override = DaySlotOverrides(night: SlotOverride.skipSlot);
      final effective = IrritationModeResolver.resolveEffectiveDay(
        plan: plan,
        products: shelf,
        date: monday,
        mode: null,
        dayOverride: override,
      );

      final decision = TonightDecisionBuilder.build(
        plannedDay: planned,
        effectiveDay: effective,
        shelf: shelf,
        today: monday,
        todayOverride: override,
      );

      expect(decision.headline, 'Tonight: Skipped');
      expect(decision.summary, contains('streak-neutral'));
      expect(decision.reasons.first, contains('skip'));
    });

    test('explains active irritation mode pausing strong actives', () {
      final shelf = [
        prod(id: 1, name: 'Gentle Cleanser', type: ProductType.cleanser),
        prod(
          id: 2,
          name: 'Retinol Night',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
        prod(id: 3, name: 'Barrier Cream', type: ProductType.moisturizer),
      ];
      final plan = RoutinePlanner.generate(shelf, today: monday);
      final planned = plan.forDate(monday);
      final mode = IrritationMode.start(
        today: monday,
        severity: IrritationSeverity.mild,
        days: 3,
      );
      final effective = IrritationModeResolver.resolveEffectiveDay(
        plan: plan,
        products: shelf,
        date: monday,
        mode: mode,
        dayOverride: null,
      );

      final decision = TonightDecisionBuilder.build(
        plannedDay: planned,
        effectiveDay: effective,
        shelf: shelf,
        today: monday,
        irritationMode: mode,
      );

      expect(decision.headline, 'Tonight: Recovery night');
      expect(decision.summary, '2 steps: Gentle Cleanser -> Barrier Cream');
      expect(decision.reasons.first, contains('Irritation mode (day 1 of 3)'));
    });

    test('explains swapped night and includes paused/expired alternatives', () {
      final shelf = [
        prod(
          id: 1,
          name: 'Paused Cleanser',
          type: ProductType.cleanser,
          status: ProductStatus.paused,
        ),
        prod(id: 2, name: 'Backup Cleanser', type: ProductType.cleanser),
        prod(
          id: 3,
          name: 'Expired Cream',
          type: ProductType.moisturizer,
          expiryDate: DateTime(2026, 12, 1),
        ),
        prod(id: 4, name: 'Fresh Cream', type: ProductType.moisturizer),
        prod(
          id: 5,
          name: 'Retinol Night',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
      ];
      final plan = RoutinePlanner.generate(shelf, today: monday);
      final planned = plan.forDate(monday);
      const override = DaySlotOverrides(night: SlotOverride.swapRest);
      final effective = IrritationModeResolver.resolveEffectiveDay(
        plan: plan,
        products: shelf,
        date: monday,
        mode: null,
        dayOverride: override,
      );

      final decision = TonightDecisionBuilder.build(
        plannedDay: planned,
        effectiveDay: effective,
        shelf: shelf,
        today: monday,
        todayOverride: override,
      );

      expect(decision.headline, 'Tonight: Rest night');
      expect(
        decision.reasons,
        anyElement(contains('Swapped tonight from Retinol night to Rest night')),
      );
      expect(
        decision.reasons,
        anyElement(
          contains('Paused Cleanser is paused — try Backup Cleanser'),
        ),
      );
      expect(
        decision.reasons,
        anyElement(
          contains('Expired Cream is expired and excluded — try Fresh Cream'),
        ),
      );
    });
  });
}
