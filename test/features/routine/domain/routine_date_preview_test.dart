import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_date_preview.dart';
import 'package:am_pm/features/routine/domain/routine_engine.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 4); // Friday (weekday 5)

  List<SkinCareProduct> sampleShelf({DateTime? cleanserExpiry}) => [
        SkinCareProduct(
          id: 1,
          name: 'Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
          expiryDate: cleanserExpiry,
        ),
        SkinCareProduct(
          id: 2,
          name: 'Retinol Serum',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
        SkinCareProduct(
          id: 3,
          name: 'AHA Toner',
          type: ProductType.toner,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.aha},
        ),
        SkinCareProduct(
          id: 4,
          name: 'Barrier Cream',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
        ),
        SkinCareProduct(
          id: 5,
          name: 'Daily SPF',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];

  test('excludes product expired before preview date and lists expiry note', () {
    final shelf = sampleShelf(cleanserExpiry: DateTime(2026, 12, 10));

    // Before expiry: cleanser included, no expiry note.
    final beforeExpiry = previewRoutineFor(
      DateTime(2026, 12, 7),
      shelf,
      RoutineConfig.defaults,
      null,
      today: today,
    );
    expect(
      beforeExpiry.dayRoutine.am.any((s) => s.product.id == 1),
      isTrue,
    );
    expect(beforeExpiry.expiryNotes, isEmpty);

    // On exact expiry date: still included, note says expires on this date.
    final onExpiry = previewRoutineFor(
      DateTime(2026, 12, 10),
      shelf,
      RoutineConfig.defaults,
      null,
      today: today,
    );
    expect(onExpiry.dayRoutine.am.any((s) => s.product.id == 1), isTrue);
    expect(onExpiry.expiryNotes, ['Cleanser expires on this date']);

    // After expiry: excluded by RoutineEngine(today: previewDate) and noted.
    final afterExpiry = previewRoutineFor(
      DateTime(2026, 12, 11),
      shelf,
      RoutineConfig.defaults,
      null,
      today: today,
    );
    expect(afterExpiry.dayRoutine.am.any((s) => s.product.id == 1), isFalse);
    expect(afterExpiry.dayRoutine.pm.any((s) => s.product.id == 1), isFalse);
    expect(afterExpiry.expiryNotes, ['Cleanser expires before this date']);
  });

  test('applies irritation mode inside active window and ignores outside', () {
    final shelf = sampleShelf();
    final mode = IrritationMode.start(
      today: today, // 4..6 Dec active, 7..13 Dec gentle restart
      severity: IrritationSeverity.mild,
      days: 3,
      gentleRestart: true,
    );

    // Inside active window (Mon/Fri retinol day: Dec 4 is Friday, Retinol night in default config)
    final insideActive = previewRoutineFor(
      DateTime(2026, 12, 4),
      shelf,
      RoutineConfig.defaults,
      mode,
      today: today,
    );
    expect(insideActive.irritationModeApplies, isTrue);
    expect(insideActive.irritationPhase, IrritationPhase.active);
    expect(insideActive.dayRoutine.pmLabel, 'Recovery night');
    expect(
      insideActive.dayRoutine.pm.any((s) => s.product.id == 2),
      isFalse,
    );

    // Outside active & restart window (Dec 14)
    final outside = previewRoutineFor(
      DateTime(2026, 12, 14),
      shelf,
      RoutineConfig.defaults,
      mode,
      today: today,
    );
    expect(outside.irritationModeApplies, isFalse);
    expect(outside.irritationPhase, IrritationPhase.inactive);
    expect(outside.dayRoutine.pmLabel, 'Retinol night');
    expect(outside.dayRoutine.pm.any((s) => s.product.id == 2), isTrue);
  });

  test('applies gentle restart window and caps extra strong nights', () {
    final shelf = sampleShelf();
    final mode = IrritationMode.start(
      today: today, // Dec 4..6 active; Dec 7 (Mon) .. Dec 13 (Sun) restart
      severity: IrritationSeverity.mild,
      days: 3,
      gentleRestart: true,
    );

    // Dec 7 (Mon): 1st Retinol night in restart -> kept.
    final firstRetinol = previewRoutineFor(
      DateTime(2026, 12, 7),
      shelf,
      RoutineConfig.defaults,
      mode,
      today: today,
    );
    expect(firstRetinol.irritationModeApplies, isTrue);
    expect(firstRetinol.irritationPhase, IrritationPhase.gentleRestart);
    expect(firstRetinol.dayRoutine.pmLabel, 'Retinol night');

    // Dec 11 (Fri): 2nd Retinol night in restart -> capped to Rest night.
    final secondRetinol = previewRoutineFor(
      DateTime(2026, 12, 11),
      shelf,
      RoutineConfig.defaults,
      mode,
      today: today,
    );
    expect(secondRetinol.irritationModeApplies, isTrue);
    expect(secondRetinol.irritationPhase, IrritationPhase.gentleRestart);
    expect(secondRetinol.dayRoutine.pmLabel, 'Rest night');
    expect(secondRetinol.dayRoutine.pm.any((s) => s.product.id == 2), isFalse);
  });

  test('today matches Today tab effective output and future dates ignore today override',
      () {
    final shelf = sampleShelf();
    final todayKey = StreakCalculator.dateKey(today);
    final overrides = {
      todayKey: const DaySlotOverrides(night: SlotOverride.swapAha),
    };

    final planToday = RoutineEngine.generate(
      shelf,
      today: today,
      config: RoutineConfig.defaults,
    );
    final todayTabEffective = IrritationModeResolver.resolveEffectiveDay(
      plan: planToday,
      products: shelf,
      date: today,
      mode: null,
      dayOverride: overrides[todayKey],
    );

    final previewToday = previewRoutineFor(
      today,
      shelf,
      RoutineConfig.defaults,
      null,
      today: today,
      dayOverrides: overrides,
    );
    expect(previewToday.isToday, isTrue);
    expect(previewToday.dayRoutine, todayTabEffective);
    expect(previewToday.dayRoutine.pmLabel, 'AHA night');

    // Next Friday (7 days later) ignores today's swap and uses planned Retinol night.
    final nextFriday = previewRoutineFor(
      DateTime(2026, 12, 11),
      shelf,
      RoutineConfig.defaults,
      null,
      today: today,
      dayOverrides: overrides,
    );
    expect(nextFriday.isToday, isFalse);
    expect(nextFriday.appliedDayOverride, isNull);
    expect(nextFriday.dayRoutine.pmLabel, 'Retinol night');
  });

  test('enforces today..today+60 day preview limit', () {
    final shelf = sampleShelf();
    final maxDate = DateTime(today.year, today.month, today.day + 60);

    final onLimit = previewRoutineFor(
      maxDate,
      shelf,
      RoutineConfig.defaults,
      null,
      today: today,
    );
    expect(onLimit.date, maxDate);

    final pastLimit = previewRoutineFor(
      DateTime(today.year, today.month, today.day + 75),
      shelf,
      RoutineConfig.defaults,
      null,
      today: today,
    );
    expect(pastLimit.date, maxDate);

    final beforeToday = previewRoutineFor(
      DateTime(today.year, today.month, today.day - 2),
      shelf,
      RoutineConfig.defaults,
      null,
      today: today,
    );
    expect(beforeToday.date, today);
  });

  test('handles empty shelf cleanly', () {
    final preview = previewRoutineFor(
      DateTime(2026, 12, 8),
      const [],
      RoutineConfig.defaults,
      null,
      today: today,
    );
    expect(preview.dayRoutine.am, isEmpty);
    expect(preview.dayRoutine.pm, isEmpty);
    expect(preview.expiryNotes, isEmpty);
    expect(preview.irritationModeApplies, isFalse);
  });
}
