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
      expect(config.isDefault, isTrue);
      expect(config.isValid, isTrue);
      expect(config.isHighFrequency, isFalse);
    });

    test('JSON round trip preserves all valid combinations', () {
      const config = RoutineConfig(
        retinolNightsPerWeek: 3,
        ahaNightsPerWeek: 2,
        maskNightsPerWeek: 4,
      );
      final encoded = jsonEncode(config.toJson());
      final decoded = RoutineConfig.fromStorageJsonString(encoded);
      expect(decoded, equals(config));
      expect(
        config.toJson(),
        equals({'retinolNights': 3, 'ahaNights': 2, 'maskNights': 4}),
      );
    });

    test('corrupt, missing, or invalid storage JSON falls back to defaults', () {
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
        '{"retinolNights": 6, "ahaNights": 2, "maskNights": 1}',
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

    test('enforces retinol + AHA <= 7 and 0..7 per-field bounds', () {
      const base = RoutineConfig(
        retinolNightsPerWeek: 5,
        ahaNightsPerWeek: 2,
        maskNightsPerWeek: 1,
      );
      expect(base.isValid, isTrue);
      // 6 + 2 = 8 -> blocked
      expect(base.withRetinolNights(6), isNull);
      // 5 + 3 = 8 -> blocked
      expect(base.withAhaNights(3), isNull);
      // Decrementing works
      expect(
        base.withAhaNights(1)?.withRetinolNights(6),
        equals(
          const RoutineConfig(
            retinolNightsPerWeek: 6,
            ahaNightsPerWeek: 1,
            maskNightsPerWeek: 1,
          ),
        ),
      );
      // 6 + 2 blocked from the other side too
      expect(
        const RoutineConfig(retinolNightsPerWeek: 6, ahaNightsPerWeek: 1)
            .withAhaNights(2),
        isNull,
      );
      // Out of 0..7 bounds blocked
      expect(base.withRetinolNights(-1), isNull);
      expect(base.withAhaNights(-1), isNull);
      expect(base.withMaskNights(-1), isNull);
      expect(base.withMaskNights(8), isNull);
      expect(
        const RoutineConfig(retinolNightsPerWeek: 7, ahaNightsPerWeek: 0)
            .withRetinolNights(8),
        isNull,
      );
      // Mask 0..7 is independent of retinol + AHA
      expect(
        base.withMaskNights(7)?.maskNightsPerWeek,
        7,
      );
      expect(
        base.withMaskNights(0)?.maskNightsPerWeek,
        0,
      );
    });

    test('soft high-frequency flag triggers only for retinol > 4 or AHA > 3', () {
      expect(
        const RoutineConfig(retinolNightsPerWeek: 4, ahaNightsPerWeek: 3)
            .isHighFrequency,
        isFalse,
      );
      expect(
        const RoutineConfig(retinolNightsPerWeek: 5, ahaNightsPerWeek: 0)
            .isHighFrequency,
        isTrue,
      );
      expect(
        const RoutineConfig(retinolNightsPerWeek: 0, ahaNightsPerWeek: 4)
            .isHighFrequency,
        isTrue,
      );
    });
  });
}
