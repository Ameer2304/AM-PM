import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_template.dart';

void main() {
  group('RoutineTemplate (AMPM-016)', () {
    test('provides 3 built-in presets and supports duplication', () {
      expect(RoutineTemplate.builtIns.length, 3);
      final preset = RoutineTemplate.builtIns.first;
      expect(preset.isBuiltIn, isTrue);

      final copy = preset.duplicate(newId: 'custom_1');
      expect(copy.isBuiltIn, isFalse);
      expect(copy.name, '${preset.name} (copy)');
      expect(copy.config, preset.config);
    });

    test('JSON round-trip and invalid payload rejection', () {
      const template = RoutineTemplate(
        id: 't1',
        name: 'Gentle Winter',
        description: 'Low actives',
        config: RoutineConfig(
          retinolNightsPerWeek: 1,
          ahaNightsPerWeek: 0,
          maskNightsPerWeek: 2,
          bufferRetinol: true,
        ),
      );

      final decoded = RoutineTemplate.tryFromJson(template.toJson());
      expect(decoded, isNotNull);
      expect(decoded!.name, 'Gentle Winter');
      expect(decoded.config, template.config);
      expect(decoded.isBuiltIn, isFalse);

      expect(RoutineTemplate.tryFromJson({'id': 'x', 'name': ''}), isNull);
    });
  });
}
