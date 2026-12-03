import 'package:am_pm/features/routine/domain/routine_engine.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/weekly_plan_formatter.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:flutter_test/flutter_test.dart';

RoutineStep _step(int id, String name, ProductType type) => RoutineStep(
      product: SkinCareProduct(id: id, name: name, type: type),
      type: type,
    );

RoutinePlan _plan({
  Map<int, DayRoutine> overrides = const {},
  List<RoutineWarning> warnings = const [],
}) {
  return RoutinePlan(
    days: {
      for (var d = 1; d <= 7; d++)
        d: overrides[d] ??
            DayRoutine(
              am: [_step(d, 'Cleanser', ProductType.cleanser)],
              pm: [_step(d, 'Cleanser', ProductType.cleanser)],
              pmLabel: 'Rest night',
            ),
    },
    warnings: warnings,
  );
}

void main() {
  group('formatWeeklyPlan', () {
    test('empty shelf lists every day with no steps', () {
      final plan = RoutineEngine.generate(const [], today: DateTime(2026, 12, 3));
      final lines = formatWeeklyPlan(plan).split('\n');
      expect(lines.first, 'AM/PM weekly plan');
      expect(lines[1], 'Monday Morning: -');
      expect(lines.where((l) => l.contains('Morning:')).length, 7);
      expect(lines.where((l) => l.contains('Night (')).length, 7);
    });

    test('rest night and mask night show the night label and ordered steps', () {
      final text = formatWeeklyPlan(_plan(overrides: {
        1: DayRoutine(
          am: [_step(1, 'Gel Cleanser', ProductType.cleanser)],
          pm: const [],
          pmLabel: 'Rest night',
        ),
        2: DayRoutine(
          am: [
            _step(2, 'Gel Cleanser', ProductType.cleanser),
            _step(3, 'SPF 50', ProductType.sunscreen),
          ],
          pm: [
            _step(2, 'Gel Cleanser', ProductType.cleanser),
            _step(4, 'Clay Mask', ProductType.mask),
          ],
          pmLabel: 'Mask night',
        ),
      }));
      expect(text, contains('Monday Night (Rest night): -'));
      expect(text, contains('Tuesday Morning: Gel Cleanser > SPF 50'));
      expect(text, contains('Tuesday Night (Mask night): Gel Cleanser > Clay Mask'));
    });

    test('warnings are listed at the end under Notes', () {
      final text = formatWeeklyPlan(_plan(warnings: const [
        RoutineWarning(code: RoutineWarningCode.missingSunscreen, message: 'No sunscreen.'),
        RoutineWarning(code: RoutineWarningCode.missingMoisturizer, message: 'No moisturizer.'),
      ]));
      final lines = text.split('\n');
      expect(lines.sublist(lines.length - 4), ['', 'Notes', '- No sunscreen.', '- No moisturizer.']);
    });

    test('no Notes section without warnings', () {
      expect(formatWeeklyPlan(_plan()), isNot(contains('Notes')));
    });

    test('long and multi-line product names stay whole on one line', () {
      final longName = 'Very ${'long ' * 30}name';
      final text = formatWeeklyPlan(_plan(overrides: {
        3: DayRoutine(
          am: [_step(9, longName, ProductType.serum), _step(10, 'Odd\n  Name', ProductType.serum)],
          pm: const [],
          pmLabel: 'Rest night',
        ),
      }));
      expect(text, contains('Wednesday Morning: $longName > Odd Name'));
      expect(text.split('\n').length, 1 + 14);
    });

    test('Monday comes first and Sunday last', () {
      final lines = formatWeeklyPlan(_plan()).split('\n');
      expect(lines[1], startsWith('Monday Morning'));
      expect(lines[2], startsWith('Monday Night'));
      expect(lines[13], startsWith('Sunday Morning'));
      expect(lines[14], startsWith('Sunday Night'));
    });

    test('a realistic plan stays under 40 lines', () {
      final products = [
        SkinCareProduct(id: 1, name: 'Cleanser', type: ProductType.cleanser),
        SkinCareProduct(
          id: 2,
          name: 'Retinol Serum',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
        SkinCareProduct(id: 3, name: 'Moisturizer', type: ProductType.moisturizer),
      ];
      final plan = RoutineEngine.generate(products, today: DateTime(2026, 12, 3));
      final lines = formatWeeklyPlan(plan).split('\n');
      expect(lines.length, lessThan(40));
      expect(lines.any((l) => l.contains('Retinol night')), isTrue);
    });
  });
}
