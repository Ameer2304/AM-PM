import 'dart:convert';

import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RoutineConfig', () {
    test('defaults are retinol 2, AHA 1, mask 1', () {
      const config = RoutineConfig();
      expect(config.retinolNightsPerWeek, 2);
      expect(config.ahaNightsPerWeek, 1);
      expect(config.maskNightsPerWeek, 1);
      expect(config.maxMaskNightsAllowed, 4);
      expect(config.isDefault, isTrue);
      expect(config.isValid, isTrue);
      expect(config.isAtMaxStrongFrequency, isFalse);
    });

    test('JSON round trip preserves valid configs within engine limits', () {
      const config = RoutineConfig(
        retinolNightsPerWeek: 3,
        ahaNightsPerWeek: 2,
        maskNightsPerWeek: 2,
      );
      final encoded = jsonEncode(config.toJson());
      final decoded = RoutineConfig.fromStorageJsonString(encoded);
      expect(decoded, equals(config));
      expect(
        config.toJson(),
        equals({'retinolNights': 3, 'ahaNights': 2, 'maskNights': 2}),
      );
    });

    test('corrupt or missing storage JSON falls back to defaults', () {
      const badInputs = <String?>[
        null,
        '',
        '   ',
        'not json',
        '[]',
        '{}',
        '{"retinolNights": 2, "ahaNights": 1}',
        '{"retinolNights": "2", "ahaNights": 1, "maskNights": 1}',
        '{"retinolNights": 2.5, "ahaNights": 1, "maskNights": 1}',
        '{"retinolNights": -1, "ahaNights": 1, "maskNights": 1}',
        '{"retinolNights": 8, "ahaNights": 0, "maskNights": 1}',
        '{"retinolNights": 2, "ahaNights": 1, "maskNights": 9}',
      ];

      for (final raw in badInputs) {
        expect(
          RoutineConfig.fromStorageJsonString(raw),
          equals(RoutineConfig.defaults),
          reason: 'Expected defaults for input: $raw',
        );
      }
    });

    test(
      'stored 1.3.0 config exceeding new limits loads clamped instead of resetting to defaults',
      () {
        final retinolFive = RoutineConfig.fromStorageJsonString(
          '{"retinolNights": 5, "ahaNights": 2, "maskNights": 1}',
        );
        expect(
          retinolFive,
          equals(
            const RoutineConfig(
              retinolNightsPerWeek: 3,
              ahaNightsPerWeek: 2,
              maskNightsPerWeek: 1,
            ),
          ),
        );

        final highMaskAndActives = RoutineConfig.fromStorageJsonString(
          '{"retinolNights": 4, "ahaNights": 3, "maskNights": 5}',
        );
        expect(
          highMaskAndActives,
          equals(
            const RoutineConfig(
              retinolNightsPerWeek: 3,
              ahaNightsPerWeek: 3,
              maskNightsPerWeek: 1,
            ),
          ),
        );
      },
    );

    test('enforces 0..3 retinol/AHA and 0..(7 - retinol - AHA) mask bounds', () {
      const base = RoutineConfig(
        retinolNightsPerWeek: 3,
        ahaNightsPerWeek: 3,
        maskNightsPerWeek: 1,
      );
      expect(base.isValid, isTrue);
      expect(base.maxMaskNightsAllowed, 1);

      expect(base.withRetinolNights(4), isNull);
      expect(base.withRetinolNights(-1), isNull);
      expect(base.withAhaNights(4), isNull);
      expect(base.withAhaNights(-1), isNull);
      expect(base.withMaskNights(2), isNull);
      expect(base.withMaskNights(-1), isNull);
      expect(base.withMaskNights(0)?.maskNightsPerWeek, 0);

      // With 0 strong nights, mask can reach 7.
      const zeroStrong = RoutineConfig(
        retinolNightsPerWeek: 0,
        ahaNightsPerWeek: 0,
        maskNightsPerWeek: 0,
      );
      expect(zeroStrong.maxMaskNightsAllowed, 7);
      expect(zeroStrong.withMaskNights(7)?.maskNightsPerWeek, 7);
      expect(zeroStrong.withMaskNights(8), isNull);
    });

    test('clamps stored mask nights down when retinol + AHA rise', () {
      const initial = RoutineConfig(
        retinolNightsPerWeek: 0,
        ahaNightsPerWeek: 0,
        maskNightsPerWeek: 6,
      );

      final afterRetinol = initial.withRetinolNights(3)!;
      expect(afterRetinol.retinolNightsPerWeek, 3);
      expect(afterRetinol.maskNightsPerWeek, 4);
      expect(afterRetinol.maxMaskNightsAllowed, 4);

      final afterAha = afterRetinol.withAhaNights(3)!;
      expect(afterAha.ahaNightsPerWeek, 3);
      expect(afterAha.maskNightsPerWeek, 1);
      expect(afterAha.maxMaskNightsAllowed, 1);
      expect(afterAha.isValid, isTrue);
    });

    test('soft max-frequency flag triggers when retinol or AHA is 3', () {
      expect(
        const RoutineConfig(retinolNightsPerWeek: 2, ahaNightsPerWeek: 2)
            .isAtMaxStrongFrequency,
        isFalse,
      );
      expect(
        const RoutineConfig(retinolNightsPerWeek: 3, ahaNightsPerWeek: 0)
            .isAtMaxStrongFrequency,
        isTrue,
      );
      expect(
        const RoutineConfig(retinolNightsPerWeek: 0, ahaNightsPerWeek: 3)
            .isAtMaxStrongFrequency,
        isTrue,
      );
    });
  });
}
