import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/features/routine/domain/retinol_ramp_up.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';

void main() {
  group('RetinolRampUp', () {
    test('starts at 1 night/week and becomes ready after 14 days', () {
      final start = DateTime(2026, 12, 1);
      final state = RetinolRampUp(startDate: start, currentNights: 1);

      expect(state.nextNights, 2);
      expect(state.daysAtCurrentStep(DateTime(2026, 12, 14)), 13);
      expect(state.isReadyToStepUp(DateTime(2026, 12, 14)), isFalse);
      expect(state.daysAtCurrentStep(DateTime(2026, 12, 15)), 14);
      expect(state.isReadyToStepUp(DateTime(2026, 12, 15)), isTrue);
    });

    test('clamps negative day diffs to 0 and stops stepping at maxRetinolNights', () {
      final start = DateTime(2026, 12, 10);
      final atMax = RetinolRampUp(
        startDate: start,
        currentNights: RoutineConfig.maxRetinolNights,
      );

      expect(atMax.daysAtCurrentStep(DateTime(2026, 12, 5)), 0);
      expect(atMax.nextNights, isNull);
      expect(atMax.isReadyToStepUp(DateTime(2027, 2, 1)), isFalse);
    });

    test('JSON round-trip and lenient rejection of invalid payloads', () {
      final state = RetinolRampUp(
        startDate: DateTime(2026, 12, 7),
        currentNights: 2,
      );
      final decoded = RetinolRampUp.tryFromJson(state.toJson());
      expect(decoded, isNotNull);
      expect(decoded!.startDate, DateTime(2026, 12, 7));
      expect(decoded.currentNights, 2);

      expect(RetinolRampUp.tryFromJson(null), isNull);
      expect(
        RetinolRampUp.tryFromJson({'startDate': '2026-12-07', 'currentNights': 0}),
        isNull,
      );
      expect(
        RetinolRampUp.tryFromJson({'startDate': '2026-12-07', 'currentNights': 9}),
        isNull,
      );
      expect(
        RetinolRampUp.tryFromJson({'startDate': 'bad-date', 'currentNights': 1}),
        isNull,
      );
    });
  });
}
