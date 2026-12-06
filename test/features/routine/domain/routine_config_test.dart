import 'dart:convert';

import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RoutineConfig', () {
    test('defaults are retinol 2, AHA 1, mask 1, bufferRetinol false', () {
      const config = RoutineConfig();
      expect(config.retinolNightsPerWeek, 2);
      expect(config.ahaNightsPerWeek, 1);
      expect(config.maskNightsPerWeek, 1);
      expect(config.bufferRetinol, isFalse);
      expect(config.maxMaskNightsAllowed, 4);
      expect(config.isDefault, isTrue);
      expect(config.isValid, isTrue);
      expect(config.isAtMaxStrongFrequency, isFalse);
      expect(experienceLevelFor(config), ExperienceLevel.intermediate);
    });

    test('JSON round trip preserves valid configs within engine limits', () {
      const config = RoutineConfig(
        retinolNightsPerWeek: 3,
        ahaNightsPerWeek: 2,
        maskNightsPerWeek: 2,
        bufferRetinol: true,
      );
      final encoded = jsonEncode(config.toJson());
      final decoded = RoutineConfig.fromStorageJsonString(encoded);
      expect(decoded, equals(config));
      expect(
        config.toJson(),
        equals({
          'retinolNights': 3,
          'ahaNights': 2,
          'maskNights': 2,
          'bufferRetinol': true,
        }),
      );
    });

    test('bufferRetinol JSON: missing defaults false, true/false round-trip, wrong type rejected',
        () {
      // Missing bufferRetinol -> false (legacy Hive and pre-1.11 backups).
      const missingJson = {'retinolNights': 1, 'ahaNights': 1, 'maskNights': 1};
      expect(
        RoutineConfig.tryFromJson(missingJson),
        equals(
          const RoutineConfig(
            retinolNightsPerWeek: 1,
            ahaNightsPerWeek: 1,
            maskNightsPerWeek: 1,
            bufferRetinol: false,
          ),
        ),
      );
      expect(
        RoutineConfig.tryFromStorageJsonString(jsonEncode(missingJson)),
        equals(
          const RoutineConfig(
            retinolNightsPerWeek: 1,
            ahaNightsPerWeek: 1,
            maskNightsPerWeek: 1,
            bufferRetinol: false,
          ),
        ),
      );

      // Explicit true and false.
      for (final flag in [true, false]) {
        final map = {
          'retinolNights': 2,
          'ahaNights': 1,
          'maskNights': 1,
          'bufferRetinol': flag,
        };
        expect(RoutineConfig.tryFromJson(map)?.bufferRetinol, flag);
        expect(
          RoutineConfig.tryFromStorageJsonString(jsonEncode(map))
              ?.bufferRetinol,
          flag,
        );
      }

      // Wrong type rejects both strict JSON and storage JSON.
      for (final bad in ['true', 'false', 1, 0, null, [], {}]) {
        final map = {
          'retinolNights': 2,
          'ahaNights': 1,
          'maskNights': 1,
          'bufferRetinol': bad,
        };
        expect(
          RoutineConfig.tryFromJson(map),
          isNull,
          reason: 'Expected null for bufferRetinol=$bad',
        );
        expect(
          RoutineConfig.tryFromStorageJsonString(jsonEncode(map)),
          isNull,
          reason: 'Expected storage null for bufferRetinol=$bad',
        );
      }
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

  group('ExperienceLevel presets', () {
    test('every preset satisfies RoutineConfig validation and maps to itself', () {
      expect(
        kExperienceLevelPresets.keys.toSet(),
        equals({
          ExperienceLevel.beginner,
          ExperienceLevel.intermediate,
          ExperienceLevel.advanced,
        }),
      );
      expect(
        kExperienceLevelPresets[ExperienceLevel.beginner],
        equals(
          const RoutineConfig(
            retinolNightsPerWeek: 1,
            ahaNightsPerWeek: 1,
            maskNightsPerWeek: 1,
          ),
        ),
      );
      expect(
        kExperienceLevelPresets[ExperienceLevel.intermediate],
        equals(RoutineConfig.defaults),
      );
      expect(
        kExperienceLevelPresets[ExperienceLevel.advanced],
        equals(
          const RoutineConfig(
            retinolNightsPerWeek: 3,
            ahaNightsPerWeek: 2,
            maskNightsPerWeek: 1,
          ),
        ),
      );

      for (final entry in kExperienceLevelPresets.entries) {
        expect(entry.value.isValid, isTrue);
        expect(experienceLevelFor(entry.value), equals(entry.key));
        // bufferRetinol does not turn a preset into Custom.
        expect(
          experienceLevelFor(entry.value.copyWith(bufferRetinol: true)),
          equals(entry.key),
        );
      }
    });

    test('every single-value deviation from each preset returns Custom', () {
      for (final entry in kExperienceLevelPresets.entries) {
        final base = entry.value;
        // Deviate retinol, AHA, and mask by +/-1 where valid and not another preset.
        final candidates = <RoutineConfig?>[
          base.withRetinolNights(base.retinolNightsPerWeek - 1),
          base.withRetinolNights(base.retinolNightsPerWeek + 1),
          base.withAhaNights(base.ahaNightsPerWeek - 1),
          base.withAhaNights(base.ahaNightsPerWeek + 1),
          base.withMaskNights(base.maskNightsPerWeek - 1),
          base.withMaskNights(base.maskNightsPerWeek + 1),
        ];

        for (final candidate in candidates.whereType<RoutineConfig>()) {
          final matchesAnyPreset = kExperienceLevelPresets.values.any(
            (p) =>
                p.retinolNightsPerWeek == candidate.retinolNightsPerWeek &&
                p.ahaNightsPerWeek == candidate.ahaNightsPerWeek &&
                p.maskNightsPerWeek == candidate.maskNightsPerWeek,
          );
          if (!matchesAnyPreset) {
            expect(
              experienceLevelFor(candidate),
              equals(ExperienceLevel.custom),
              reason:
                  'Expected Custom for (${candidate.retinolNightsPerWeek}, ${candidate.ahaNightsPerWeek}, ${candidate.maskNightsPerWeek})',
            );
          }
        }
      }
    });

    test('withExperienceLevel preserves bufferRetinol and reset restores Intermediate + buffer off',
        () {
      const bufferedCustom = RoutineConfig(
        retinolNightsPerWeek: 0,
        ahaNightsPerWeek: 2,
        maskNightsPerWeek: 3,
        bufferRetinol: true,
      );
      expect(experienceLevelFor(bufferedCustom), ExperienceLevel.custom);
      expect(bufferedCustom.isDefault, isFalse);

      final asBeginner =
          bufferedCustom.withExperienceLevel(ExperienceLevel.beginner)!;
      expect(experienceLevelFor(asBeginner), ExperienceLevel.beginner);
      expect(asBeginner.retinolNightsPerWeek, 1);
      expect(asBeginner.ahaNightsPerWeek, 1);
      expect(asBeginner.maskNightsPerWeek, 1);
      expect(asBeginner.bufferRetinol, isTrue);

      expect(bufferedCustom.withExperienceLevel(ExperienceLevel.custom), isNull);

      // Reset to defaults selects Intermediate and turns buffer off.
      expect(
        experienceLevelFor(RoutineConfig.defaults),
        ExperienceLevel.intermediate,
      );
      expect(RoutineConfig.defaults.bufferRetinol, isFalse);
      expect(
        RoutineConfig.defaults.copyWith(bufferRetinol: true).isDefault,
        isFalse,
      );
    });
  });
}
