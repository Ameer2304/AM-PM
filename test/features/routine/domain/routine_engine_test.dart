import 'package:am_pm/features/routine/domain/routine_engine.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';

SkinCareProduct _product({
  required int id,
  required String name,
  required ProductType type,
  UseTime useTime = UseTime.both,
  Set<ActiveIngredient> actives = const {},
  DateTime? expiryDate,
}) {
  return SkinCareProduct(
    id: id,
    name: name,
    type: type,
    useTime: useTime,
    actives: actives,
    expiryDate: expiryDate,
  );
}

void main() {
  final fixedToday = DateTime(2026, 11, 28);

  group('RoutineEngine', () {
    test(
        'layering order is correct in AM and PM; sunscreen is last in AM and never in PM',
        () {
      final shelf = [
        _product(
          id: 7,
          name: 'Daily SPF',
          type: ProductType.sunscreen,
          useTime: UseTime.both, // Even if marked both/pm, must be AM only
        ),
        _product(
          id: 6,
          name: 'Barrier Cream',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
        ),
        _product(
          id: 5,
          name: 'Soothing Treatment',
          type: ProductType.treatment,
          useTime: UseTime.both,
          actives: {ActiveIngredient.centella},
        ),
        _product(
          id: 4,
          name: 'Alpha Serum',
          type: ProductType.serum,
          useTime: UseTime.both,
          actives: {ActiveIngredient.alphaArbutin},
        ),
        _product(
          id: 3,
          name: 'Niacinamide Serum',
          type: ProductType.serum,
          useTime: UseTime.both,
          actives: {ActiveIngredient.niacinamide},
        ),
        _product(
          id: 2,
          name: 'Hydrating Toner',
          type: ProductType.toner,
          useTime: UseTime.both,
        ),
        _product(
          id: 8,
          name: 'Clay Mask',
          type: ProductType.mask,
          useTime: UseTime.am, // Mask is always PM only
        ),
        _product(
          id: 1,
          name: 'Gentle Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
        ),
      ];

      final plan = RoutineEngine.generate(shelf, today: fixedToday);

      for (var day = 1; day <= 7; day++) {
        final routine = plan.days[day]!;
        expect(
          routine.am.map((s) => s.product.name).toList(),
          [
            'Gentle Cleanser',
            'Hydrating Toner',
            'Niacinamide Serum',
            'Alpha Serum',
            'Soothing Treatment',
            'Barrier Cream',
            'Daily SPF',
          ],
        );
        expect(routine.am.last.type, ProductType.sunscreen);
        expect(
          routine.pm.any((s) => s.type == ProductType.sunscreen),
          isFalse,
        );
        expect(
          routine.am.any((s) => s.type == ProductType.mask),
          isFalse,
        );
      }

      // First rest night (Monday, since no strong actives) is Mask night; mask goes right after cleanser.
      final monday = plan.days[DateTime.monday]!;
      expect(monday.pmLabel, 'Mask night');
      expect(
        monday.pm.map((s) => s.product.name).toList(),
        [
          'Gentle Cleanser',
          'Clay Mask',
          'Hydrating Toner',
          'Niacinamide Serum',
          'Alpha Serum',
          'Soothing Treatment',
          'Barrier Cream',
        ],
      );

      // Tuesday is a Rest night without mask.
      final tuesday = plan.days[DateTime.tuesday]!;
      expect(tuesday.pmLabel, 'Rest night');
      expect(
        tuesday.pm.map((s) => s.product.name).toList(),
        [
          'Gentle Cleanser',
          'Hydrating Toner',
          'Niacinamide Serum',
          'Alpha Serum',
          'Soothing Treatment',
          'Barrier Cream',
        ],
      );
    });

    test('no weekday has both retinol and AHA', () {
      final shelf = [
        _product(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        _product(
          id: 2,
          name: 'Retinol Serum',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
        _product(
          id: 3,
          name: 'AHA Toner',
          type: ProductType.toner,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.aha},
        ),
        _product(id: 4, name: 'Moisturizer', type: ProductType.moisturizer),
        _product(
          id: 5,
          name: 'Sunscreen',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];

      final plan = RoutineEngine.generate(
        shelf,
        today: fixedToday,
        config: const RoutineConfig(
          retinolNightsPerWeek: 3,
          ahaNightsPerWeek: 3,
        ),
      );

      for (var day = 1; day <= 7; day++) {
        final routine = plan.days[day]!;
        final allSteps = [...routine.am, ...routine.pm];
        final hasRetinol = allSteps.any(
          (s) => s.product.actives.contains(ActiveIngredient.retinol),
        );
        final hasAha = allSteps.any(
          (s) => s.product.actives.contains(ActiveIngredient.aha),
        );
        expect(hasRetinol && hasAha, isFalse,
            reason: 'Weekday $day has both retinol and AHA');
      }
    });

    test(
        'retinol appears on exactly retinolNightsPerWeek nights and AHA on ahaNightsPerWeek nights',
        () {
      final shelf = [
        _product(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        _product(
          id: 2,
          name: 'Retinol',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
        _product(
          id: 3,
          name: 'AHA',
          type: ProductType.toner,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.aha},
        ),
        _product(id: 4, name: 'Moisturizer', type: ProductType.moisturizer),
        _product(
          id: 5,
          name: 'SPF',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];

      // Default config: 2 retinol, 1 AHA -> S = 3 -> Mon (1), Wed (3), Fri (5).
      final defaultPlan = RoutineEngine.generate(shelf, today: fixedToday);
      final retinolDays = [
        for (var d = 1; d <= 7; d++)
          if (defaultPlan.days[d]!.pmLabel == 'Retinol night') d,
      ];
      final ahaDays = [
        for (var d = 1; d <= 7; d++)
          if (defaultPlan.days[d]!.pmLabel == 'AHA night') d,
      ];

      expect(retinolDays, [1, 5]);
      expect(ahaDays, [3]);

      // Custom config: 3 retinol, 2 AHA -> clamped to 0..3.
      final customPlan = RoutineEngine.generate(
        shelf,
        today: fixedToday,
        config: const RoutineConfig(
          retinolNightsPerWeek: 5, // clamps to 3
          ahaNightsPerWeek: 2,
        ),
      );
      final customRetinolCount = customPlan.days.values
          .where((d) => d.pmLabel == 'Retinol night')
          .length;
      final customAhaCount =
          customPlan.days.values.where((d) => d.pmLabel == 'AHA night').length;

      expect(customRetinolCount, 3);
      expect(customAhaCount, 2);
    });

    test('retinol product marked am or both is placed in PM only with warning',
        () {
      final shelfAm = [
        _product(
          id: 1,
          name: 'Day Retinol',
          type: ProductType.treatment,
          useTime: UseTime.am,
          actives: {ActiveIngredient.retinol},
        ),
      ];
      final planAm = RoutineEngine.generate(shelfAm, today: fixedToday);

      for (final day in planAm.days.values) {
        expect(day.am.any((s) => s.product.id == 1), isFalse);
      }
      expect(
        planAm.days.values
            .where((d) => d.pm.any((s) => s.product.id == 1))
            .length,
        2,
      );
      expect(
        planAm.warnings.any(
          (w) =>
              w.code == RoutineWarningCode.strongActiveMovedToNight &&
              w.message.contains('Day Retinol'),
        ),
        isTrue,
      );

      final shelfBoth = [
        _product(
          id: 2,
          name: 'Both Retinol',
          type: ProductType.treatment,
          useTime: UseTime.both,
          actives: {ActiveIngredient.retinol},
        ),
      ];
      final planBoth = RoutineEngine.generate(shelfBoth, today: fixedToday);

      for (final day in planBoth.days.values) {
        expect(day.am.any((s) => s.product.id == 2), isFalse);
      }
      expect(
        planBoth.days.values
            .where((d) => d.pm.any((s) => s.product.id == 2))
            .length,
        2,
      );
      expect(
        planBoth.warnings.any(
          (w) =>
              w.code == RoutineWarningCode.strongActiveMovedToNight &&
              w.message.contains('Both Retinol'),
        ),
        isTrue,
      );
    });

    test('no-sunscreen warning appears when there is no sunscreen', () {
      final shelf = [
        _product(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        _product(id: 2, name: 'Moisturizer', type: ProductType.moisturizer),
      ];

      final plan = RoutineEngine.generate(shelf, today: fixedToday);

      expect(
        plan.warnings,
        contains(
          const RoutineWarning(
            code: RoutineWarningCode.missingSunscreen,
            message: 'Add a sunscreen: it matters for dark marks',
          ),
        ),
      );
    });

    test('expired product is excluded with a warning naming it', () {
      final shelf = [
        _product(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        _product(
          id: 2,
          name: 'Old Vitamin C',
          type: ProductType.serum,
          expiryDate: DateTime(2026, 11, 27), // yesterday
        ),
        _product(
          id: 3,
          name: 'Fresh Serum',
          type: ProductType.serum,
          expiryDate: DateTime(2026, 11, 28), // today -> not expired
        ),
        _product(id: 4, name: 'Moisturizer', type: ProductType.moisturizer),
        _product(
          id: 5,
          name: 'SPF',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];

      final plan = RoutineEngine.generate(shelf, today: fixedToday);

      for (final day in plan.days.values) {
        expect(day.am.any((s) => s.product.id == 2), isFalse);
        expect(day.pm.any((s) => s.product.id == 2), isFalse);
        expect(day.am.any((s) => s.product.id == 3), isTrue);
      }

      expect(
        plan.warnings.any(
          (w) =>
              w.code == RoutineWarningCode.expiredProduct &&
              w.message.contains('Old Vitamin C'),
        ),
        isTrue,
      );
    });

    test('two retinol products rotate across retinol nights and never share a night',
        () {
      final shelf = [
        _product(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        _product(
          id: 20,
          name: 'Retinol B',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
        _product(
          id: 10,
          name: 'Retinol A',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
        _product(id: 30, name: 'Moisturizer', type: ProductType.moisturizer),
        _product(
          id: 40,
          name: 'SPF',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];

      final plan = RoutineEngine.generate(
        shelf,
        today: fixedToday,
        config: const RoutineConfig(retinolNightsPerWeek: 3),
      );

      final retinolNightProducts = <String>[];
      for (var d = 1; d <= 7; d++) {
        final routine = plan.days[d]!;
        final retinolSteps = routine.pm
            .where((s) => s.product.actives.contains(ActiveIngredient.retinol))
            .toList();
        expect(retinolSteps.length, lessThanOrEqualTo(1));
        if (retinolSteps.length == 1) {
          retinolNightProducts.add(retinolSteps.first.product.name);
        }
      }

      // Rotates in id order: 10 (Retinol A), 20 (Retinol B), 10 (Retinol A).
      expect(retinolNightProducts, ['Retinol A', 'Retinol B', 'Retinol A']);
    });

    test('the same input gives an identical plan twice', () {
      final shelf = [
        _product(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        _product(
          id: 2,
          name: 'AHA Toner',
          type: ProductType.toner,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.aha},
        ),
        _product(
          id: 3,
          name: 'Retinol',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
        _product(id: 4, name: 'Moisturizer', type: ProductType.moisturizer),
        _product(
          id: 5,
          name: 'SPF',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];

      final plan1 = RoutineEngine.generate(shelf, today: fixedToday);
      final plan2 =
          RoutineEngine.generate(shelf.reversed.toList(), today: fixedToday);

      expect(plan1, equals(plan2));
      expect(plan1.forDate(DateTime(2026, 11, 23)), equals(plan1.days[1]));
    });

    test('an empty shelf gives empty routines without crashing', () {
      final plan = RoutineEngine.generate(const [], today: fixedToday);

      expect(plan.days.length, 7);
      for (var day = 1; day <= 7; day++) {
        final routine = plan.days[day]!;
        expect(routine.am, isEmpty);
        expect(routine.pm, isEmpty);
        expect(routine.pmLabel, 'Rest night');
      }

      final warningCodes = plan.warnings.map((w) => w.code).toSet();
      expect(
        warningCodes,
        containsAll([
          RoutineWarningCode.missingSunscreen,
          RoutineWarningCode.missingCleanser,
          RoutineWarningCode.missingMoisturizer,
        ]),
      );
    });

    test('product with both retinol and AHA is treated as retinol with warning',
        () {
      final shelf = [
        _product(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        _product(
          id: 2,
          name: 'Power Peel',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol, ActiveIngredient.aha},
        ),
        _product(id: 3, name: 'Moisturizer', type: ProductType.moisturizer),
        _product(
          id: 4,
          name: 'SPF',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];

      final plan = RoutineEngine.generate(shelf, today: fixedToday);

      expect(
        plan.warnings.any(
          (w) =>
              w.code == RoutineWarningCode.retinolAndAhaInSameProduct &&
              w.message.contains('Power Peel'),
        ),
        isTrue,
      );
      expect(
        plan.days.values.where((d) => d.pmLabel == 'Retinol night').length,
        2,
      );
      expect(
        plan.days.values.where((d) => d.pmLabel == 'AHA night').length,
        0,
      );
    });

    test('warns when multiple cleansers or multiple sunscreens share a slot',
        () {
      final shelf = [
        _product(id: 1, name: 'Cleanser 1', type: ProductType.cleanser),
        _product(id: 2, name: 'Cleanser 2', type: ProductType.cleanser),
        _product(id: 3, name: 'Moisturizer', type: ProductType.moisturizer),
        _product(
          id: 4,
          name: 'SPF 1',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
        _product(
          id: 5,
          name: 'SPF 2',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];

      final plan = RoutineEngine.generate(shelf, today: fixedToday);

      expect(
        plan.warnings.any((w) => w.code == RoutineWarningCode.multipleCleansers),
        isTrue,
      );
      expect(
        plan.warnings
            .any((w) => w.code == RoutineWarningCode.multipleSunscreens),
        isTrue,
      );
      // Does not drop any products.
      expect(
        plan.days[1]!.am.where((s) => s.type == ProductType.cleanser).length,
        2,
      );
      expect(
        plan.days[1]!.am.where((s) => s.type == ProductType.sunscreen).length,
        2,
      );
    });

    test('sample shelf prints full 7-day AM/PM plan as plain text', () {
      final sampleShelf = [
        _product(
          id: 1,
          name: 'Gentle Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
        ),
        _product(
          id: 2,
          name: 'AHA Exfoliating Toner',
          type: ProductType.toner,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.aha},
        ),
        _product(
          id: 3,
          name: 'Retinol Night Treatment',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
        _product(
          id: 4,
          name: 'Niacinamide Serum',
          type: ProductType.serum,
          useTime: UseTime.both,
          actives: {ActiveIngredient.niacinamide},
        ),
        _product(
          id: 5,
          name: 'Alpha Arbutin Serum',
          type: ProductType.serum,
          useTime: UseTime.both,
          actives: {ActiveIngredient.alphaArbutin},
        ),
        _product(
          id: 6,
          name: 'Centella Moisturizer',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
          actives: {ActiveIngredient.centella},
        ),
        _product(
          id: 7,
          name: 'Daily Sunscreen',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];

      final plan = RoutineEngine.generate(sampleShelf, today: fixedToday);

      const dayNames = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];

      final buffer = StringBuffer();
      buffer.writeln('=== 7-DAY AM/PM ROUTINE PLAN ===');
      for (var day = 1; day <= 7; day++) {
        final routine = plan.days[day]!;
        final amList = routine.am
            .map((s) => '${s.product.name} (${s.type.label})')
            .join(' -> ');
        final pmList = routine.pm
            .map((s) => '${s.product.name} (${s.type.label})')
            .join(' -> ');
        buffer.writeln('${dayNames[day - 1]} [${routine.pmLabel}]');
        buffer.writeln('  AM: $amList');
        buffer.writeln('  PM: $pmList');
      }
      buffer.writeln('Warnings:');
      if (plan.warnings.isEmpty) {
        buffer.writeln('  None');
      } else {
        for (final w in plan.warnings) {
          buffer.writeln('  - [${w.code.name}] ${w.message}');
        }
      }

      // ignore: avoid_print
      print(buffer.toString());

      expect(plan.warnings, isEmpty);
      expect(plan.days[1]!.pmLabel, 'Retinol night');
      expect(plan.days[3]!.pmLabel, 'AHA night');
      expect(plan.days[5]!.pmLabel, 'Retinol night');
      expect(plan.days[2]!.pmLabel, 'Rest night');
      expect(plan.days[4]!.pmLabel, 'Rest night');
      expect(plan.days[6]!.pmLabel, 'Rest night');
      expect(plan.days[7]!.pmLabel, 'Rest night');

      // On AHA night (Wednesday), the AHA toner is placed in the treatment position (after serums, before moisturizer).
      expect(
        plan.days[3]!.pm.map((s) => s.product.name).toList(),
        [
          'Gentle Cleanser',
          'Niacinamide Serum',
          'Alpha Arbutin Serum',
          'AHA Exfoliating Toner',
          'Centella Moisturizer',
        ],
      );
    });

    test(
      'exhaustive config regression: retinol 0-7, AHA 0-(7-retinol), mask 0-7 never clash and honor engine clamps',
      () {
        final shelf = [
          _product(id: 1, name: 'Cleanser', type: ProductType.cleanser),
          _product(
            id: 2,
            name: 'Retinol',
            type: ProductType.treatment,
            useTime: UseTime.pm,
            actives: {ActiveIngredient.retinol},
          ),
          _product(
            id: 3,
            name: 'AHA',
            type: ProductType.toner,
            useTime: UseTime.pm,
            actives: {ActiveIngredient.aha},
          ),
          _product(
            id: 4,
            name: 'Sheet Mask',
            type: ProductType.mask,
            useTime: UseTime.pm,
          ),
          _product(id: 5, name: 'Moisturizer', type: ProductType.moisturizer),
          _product(
            id: 6,
            name: 'Sunscreen',
            type: ProductType.sunscreen,
            useTime: UseTime.am,
          ),
        ];

        var checked = 0;
        for (var retinol = 0; retinol <= 7; retinol++) {
          for (var aha = 0; aha <= 7 - retinol; aha++) {
            for (var mask = 0; mask <= 7; mask++) {
              final plan = RoutineEngine.generate(
                shelf,
                today: fixedToday,
                config: RoutineConfig(
                  retinolNightsPerWeek: retinol,
                  ahaNightsPerWeek: aha,
                  maskNightsPerWeek: mask,
                ),
              );

              // Existing engine limits: retinol & AHA each clamp to 0..3 (max 6
              // strong nights/week); masks clamp to available rest nights.
              final expectedRetinol = retinol.clamp(0, 3);
              final expectedAha = aha.clamp(0, 3);
              final expectedRestSlots = 7 - expectedRetinol - expectedAha;
              final expectedMask = mask.clamp(0, expectedRestSlots);
              final expectedRest = expectedRestSlots - expectedMask;

              var actualRetinol = 0;
              var actualAha = 0;
              var actualMask = 0;
              var actualRest = 0;

              for (var day = 1; day <= 7; day++) {
                final routine = plan.days[day]!;
                final hasRetinol = routine.pm.any(
                  (s) => s.product.actives.contains(ActiveIngredient.retinol),
                );
                final hasAha = routine.pm.any(
                  (s) => s.product.actives.contains(ActiveIngredient.aha),
                );
                final hasMask = routine.pm.any(
                  (s) => s.product.type == ProductType.mask,
                );

                expect(
                  hasRetinol && hasAha,
                  isFalse,
                  reason:
                      'Clash on weekday $day for r=$retinol, a=$aha, m=$mask',
                );
                expect(
                  (hasRetinol || hasAha) && hasMask,
                  isFalse,
                  reason:
                      'Mask on strong night $day for r=$retinol, a=$aha, m=$mask',
                );

                switch (routine.pmLabel) {
                  case 'Retinol night':
                    expect(hasRetinol, isTrue);
                    actualRetinol++;
                  case 'AHA night':
                    expect(hasAha, isTrue);
                    actualAha++;
                  case 'Mask night':
                    expect(hasMask, isTrue);
                    actualMask++;
                  case 'Rest night':
                    expect(hasRetinol || hasAha || hasMask, isFalse);
                    actualRest++;
                  default:
                    fail('Unexpected pmLabel: ${routine.pmLabel}');
                }
              }

              expect(actualRetinol, expectedRetinol,
                  reason: 'r=$retinol, a=$aha, m=$mask');
              expect(actualAha, expectedAha,
                  reason: 'r=$retinol, a=$aha, m=$mask');
              expect(actualMask, expectedMask,
                  reason: 'r=$retinol, a=$aha, m=$mask');
              expect(actualRest, expectedRest,
                  reason: 'r=$retinol, a=$aha, m=$mask');
              checked++;
            }
          }
        }
        // 36 (retinol, aha) pairs with r+a <= 7 * 8 mask values = 288 configs.
        expect(checked, 288);
      },
    );
  });
}
