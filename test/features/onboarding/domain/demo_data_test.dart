import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/features/onboarding/domain/demo_data.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';

void main() {
  group('Demo shelf data (AMPM-071)', () {
    test('builds a 6-product shelf with unique IDs and valid weekly plan', () {
      final shelf = buildDemoShelf();
      expect(shelf.length, 6);
      expect(shelf.map((p) => p.id).toSet().length, 6);

      final plan = RoutinePlanner.generate(shelf);
      expect(plan.days.length, 7);
      for (final day in plan.days.values) {
        expect(day.am, isNotEmpty);
        expect(day.pm, isNotEmpty);
      }
    });
  });
}
