import 'dart:convert';

import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/skin_diary_entry.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_template.dart';
import 'package:am_pm/features/track_product/domain/entities/expiry_reminder.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/track_product/domain/purchase_checker.dart';
import 'package:flutter_test/flutter_test.dart';

BackupData _sampleBackup() {
  return BackupData(
    exportedAt: DateTime(2026, 11, 28, 20, 30, 15),
    appVersion: '1.1.0+3',
    products: [
      SkinCareProduct(
        id: 101,
        name: 'Gentle Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.both,
        actives: const {ActiveIngredient.centella},
        openedDate: DateTime(2026, 10, 1),
        expiryDate: DateTime(2027, 4, 1),
        expiryReminder: ExpiryReminder.oneWeekBefore,
      ),
      SkinCareProduct(
        id: 102,
        name: 'Hydrating Toner',
        type: ProductType.toner,
        useTime: UseTime.am,
        actives: const {
          ActiveIngredient.niacinamide,
          ActiveIngredient.alphaArbutin,
        },
        openedDate: null,
        expiryDate: DateTime(2027, 6, 15),
        expiryReminder: ExpiryReminder.twoWeeksBefore,
      ),
      SkinCareProduct(
        id: 103,
        name: 'Multi Active Serum',
        type: ProductType.serum,
        useTime: UseTime.pm,
        actives: const {
          ActiveIngredient.niacinamide,
          ActiveIngredient.alphaArbutin,
          ActiveIngredient.centella,
        },
        openedDate: DateTime(2026, 11, 1),
        expiryDate: null,
        expiryReminder: null,
      ),
      SkinCareProduct(
        id: 104,
        name: 'Retinol Night Treatment',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: const {ActiveIngredient.retinol},
        expiryDate: DateTime(2027, 1, 20),
        expiryReminder: ExpiryReminder.oneMonthBefore,
        note: 'pea-sized amount, avoid eye area',
      ),
      SkinCareProduct(
        id: 105,
        name: 'AHA Exfoliant',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: const {ActiveIngredient.aha},
      ),
      SkinCareProduct(
        id: 106,
        name: 'Barrier Moisturizer',
        type: ProductType.moisturizer,
        useTime: UseTime.both,
        actives: const {},
      ),
      SkinCareProduct(
        id: 107,
        name: 'Daily Sunscreen SPF 50',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
        actives: const {},
        expiryDate: DateTime(2027, 8, 1),
        expiryReminder: null,
      ),
      SkinCareProduct(
        id: 108,
        name: 'Soothing Mask',
        type: ProductType.mask,
        useTime: UseTime.pm,
        actives: const {
          ActiveIngredient.centella,
          ActiveIngredient.azelaicAcid,
          ActiveIngredient.vitaminC,
          ActiveIngredient.bha,
          ActiveIngredient.benzoylPeroxide,
          ActiveIngredient.tranexamicAcid,
        },
      ),
    ],
    dailyLogs: const {
      '2026-11-27': DailyLogRecord(
        amCheckedIds: {101, 102, 106, 107},
        pmCheckedIds: {101, 104, 106},
        done: true,
      ),
      '2026-11-28': DailyLogRecord(
        amCheckedIds: {101, 107},
        pmCheckedIds: {},
        done: false,
      ),
    },
    reminderSettings: ReminderSettings(
      morningEnabled: true,
      morningTime: const ReminderTime(hour: 7, minute: 15),
      nightEnabled: false,
      nightTime: const ReminderTime(hour: 22, minute: 0),
      pausedUntil: DateTime(2026, 12, 2),
      pausedDates: const {'2026-11-29', '2026-11-30', '2026-12-01'},
    ),
    themeMode: 'dark',
    routineConfig: const RoutineConfig(
      retinolNightsPerWeek: 3,
      ahaNightsPerWeek: 2,
      maskNightsPerWeek: 0,
      bufferRetinol: true,
    ),
    dayOverrides: const {
      '2026-11-28': DaySlotOverrides(
        morning: SlotOverride.skipActive,
        night: SlotOverride.swapRetinol,
      ),
      '2026-11-27': DaySlotOverrides(
        morning: SlotOverride.skipSlot,
        night: SlotOverride.skipSlot,
      ),
    },
    irritationMode: IrritationMode(
      startDate: DateTime(2026, 11, 28),
      endDate: DateTime(2026, 12, 4),
      severity: IrritationSeverity.moderate,
      gentleRestart: true,
    ),
  );
}

Map<String, dynamic> _sampleJsonMap() {
  return jsonDecode(BackupCodec.encode(_sampleBackup()))
      as Map<String, dynamic>;
}

void main() {
  group('BackupCodec round trip', () {
    test(
      'preserves all product fields, optional nulls, all enums, actives, logs, reminders, pausedDates, and themeMode',
      () {
        final original = _sampleBackup();
        final encoded = BackupCodec.encode(original);

        // Verify top-level JSON shape and absence of excluded keys.
        final parsed = jsonDecode(encoded) as Map<String, dynamic>;
        expect(parsed['app'], 'am_pm');
        expect(parsed['schemaVersion'], 1);
        expect(parsed['appVersion'], '1.1.0+3');
        final data = parsed['data'] as Map<String, dynamic>;
        expect(
          data.keys.toSet(),
          {
            'products',
            'dailyLogs',
            'reminderSettings',
            'pausedDates',
            'themeMode',
            'routineConfig',
            'dayOverrides',
            'irritationMode',
          },
        );
        expect(
          (data['reminderSettings'] as Map<String, dynamic>)
              .containsKey('pausedDates'),
          isFalse,
        );

        final result = BackupCodec.decode(encoded);
        expect(result, isA<BackupDecodeSuccess>());
        final decoded = (result as BackupDecodeSuccess).data;
        expect(decoded, equals(original));

        // Verify all enum variants were exercised.
        expect(
          decoded.products.map((p) => p.type).toSet(),
          ProductType.values.toSet(),
        );
        expect(
          decoded.products.map((p) => p.useTime).toSet(),
          UseTime.values.toSet(),
        );
        expect(
          decoded.products.expand((p) => p.actives).toSet(),
          ActiveIngredient.values.toSet(),
        );
        expect(
          decoded.products
              .map((p) => p.expiryReminder)
              .whereType<ExpiryReminder>()
              .toSet(),
          ExpiryReminder.values.toSet(),
        );
      },
    );

    test('round-trips all valid theme modes and empty collections', () {
      for (final mode in ['system', 'light', 'dark']) {
        final original = BackupData(
          exportedAt: DateTime(2026, 11, 28, 9, 0),
          products: const [],
          dailyLogs: const {},
          reminderSettings: const ReminderSettings(),
          themeMode: mode,
        );
        final decoded = BackupCodec.decode(BackupCodec.encode(original));
        expect(decoded, isA<BackupDecodeSuccess>());
        expect((decoded as BackupDecodeSuccess).data, equals(original));
      }
    });

    test('round-trips a 400-day daily log history accurately', () {
      final start = DateTime(2025, 10, 1);
      final logs = <String, DailyLogRecord>{};
      for (var i = 0; i < 400; i++) {
        final d = DateTime(start.year, start.month, start.day + i);
        final key =
            '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        logs[key] = DailyLogRecord(
          amCheckedIds: i.isEven ? const {101, 107} : const {101},
          pmCheckedIds: i % 3 == 0 ? const {101, 104, 106} : const {},
          done: i.isEven && i % 3 == 0,
        );
      }

      final original = BackupData(
        exportedAt: DateTime(2026, 11, 28, 12, 0),
        products: _sampleBackup().products,
        dailyLogs: logs,
        reminderSettings: const ReminderSettings(morningEnabled: true),
        themeMode: 'system',
      );

      final result = BackupCodec.decode(BackupCodec.encode(original));
      expect(result, isA<BackupDecodeSuccess>());
      final decoded = (result as BackupDecodeSuccess).data;
      expect(decoded.dailyLogs.length, 400);
      expect(decoded, equals(original));
    });

    test(
      'old-format schemaVersion 1 backup without routineConfig, dayOverrides, or irritationMode imports with defaults',
      () {
        final legacyJson = _sampleJsonMap();
        final data = legacyJson['data'] as Map<String, dynamic>;
        data.remove('routineConfig');
        data.remove('dayOverrides');
        data.remove('irritationMode');

        final result = BackupCodec.decode(jsonEncode(legacyJson));
        expect(result, isA<BackupDecodeSuccess>());
        final decoded = (result as BackupDecodeSuccess).data;
        expect(decoded.routineConfig, equals(RoutineConfig.defaults));
        expect(decoded.dayOverrides, isEmpty);
        expect(decoded.irritationMode, isNull);
      },
    );

    test(
      'old-format schemaVersion 1 backup with routineConfig missing bufferRetinol imports as false',
      () {
        final legacyJson = _sampleJsonMap();
        final data = legacyJson['data'] as Map<String, dynamic>;
        (data['routineConfig'] as Map<String, dynamic>).remove('bufferRetinol');

        final result = BackupCodec.decode(jsonEncode(legacyJson));
        expect(result, isA<BackupDecodeSuccess>());
        final decoded = (result as BackupDecodeSuccess).data;
        expect(decoded.routineConfig.retinolNightsPerWeek, 3);
        expect(decoded.routineConfig.ahaNightsPerWeek, 2);
        expect(decoded.routineConfig.maskNightsPerWeek, 0);
        expect(decoded.routineConfig.bufferRetinol, isFalse);
      },
    );
  });

  group('BackupCodec decode failures', () {
    void expectFailure(
      String input,
      BackupDecodeFailureType expectedType,
      String expectedUserMessage,
    ) {
      final result = BackupCodec.decode(input);
      expect(result, isA<BackupDecodeError>());
      final failure = (result as BackupDecodeError).failure;
      expect(failure.type, expectedType);
      expect(failure.userMessage, expectedUserMessage);
    }

    test('empty string fails with notJson', () {
      expectFailure(
        '',
        BackupDecodeFailureType.notJson,
        'The file is damaged',
      );
      expectFailure(
        '   \n\t  ',
        BackupDecodeFailureType.notJson,
        'The file is damaged',
      );
    });

    test('non-JSON text and truncated JSON fail with notJson', () {
      expectFailure(
        'this is just random text, not json at all',
        BackupDecodeFailureType.notJson,
        'The file is damaged',
      );
      final encoded = BackupCodec.encode(_sampleBackup());
      final truncated = encoded.substring(0, encoded.length ~/ 2);
      expectFailure(
        truncated,
        BackupDecodeFailureType.notJson,
        'The file is damaged',
      );
      expectFailure(
        '[1, 2, 3]',
        BackupDecodeFailureType.notJson,
        'The file is damaged',
      );
    });

    test('JSON from another app fails with wrongApp', () {
      expectFailure(
        jsonEncode({'app': 'some_other_app', 'schemaVersion': 1, 'data': {}}),
        BackupDecodeFailureType.wrongApp,
        'This file is not an AM/PM backup',
      );
      expectFailure(
        jsonEncode({'hello': 'world'}),
        BackupDecodeFailureType.wrongApp,
        'This file is not an AM/PM backup',
      );
    });

    test('missing or invalid schemaVersion fails with unsupportedSchemaVersion',
        () {
      final missing = _sampleJsonMap()..remove('schemaVersion');
      expectFailure(
        jsonEncode(missing),
        BackupDecodeFailureType.unsupportedSchemaVersion,
        'The file is damaged',
      );

      final zero = _sampleJsonMap()..['schemaVersion'] = 0;
      expectFailure(
        jsonEncode(zero),
        BackupDecodeFailureType.unsupportedSchemaVersion,
        'The file is damaged',
      );

      final stringVer = _sampleJsonMap()..['schemaVersion'] = '1';
      expectFailure(
        jsonEncode(stringVer),
        BackupDecodeFailureType.unsupportedSchemaVersion,
        'The file is damaged',
      );
    });

    test('schemaVersion 2 fails with newerSchemaVersion', () {
      final newer = _sampleJsonMap()..['schemaVersion'] = 2;
      expectFailure(
        jsonEncode(newer),
        BackupDecodeFailureType.newerSchemaVersion,
        'This backup was made by a newer version',
      );
    });

    test('missing or wrongly typed sections fail with invalidSection', () {
      for (final section in [
        'products',
        'dailyLogs',
        'reminderSettings',
        'pausedDates',
        'themeMode',
      ]) {
        final missingSection = _sampleJsonMap();
        (missingSection['data'] as Map<String, dynamic>).remove(section);
        expectFailure(
          jsonEncode(missingSection),
          BackupDecodeFailureType.invalidSection,
          'The file is damaged',
        );
      }

      // Wrong types for sections
      final badTheme = _sampleJsonMap();
      (badTheme['data'] as Map<String, dynamic>)['themeMode'] = 'neon';
      expectFailure(
        jsonEncode(badTheme),
        BackupDecodeFailureType.invalidSection,
        'The file is damaged',
      );

      final badLogs = _sampleJsonMap();
      (badLogs['data'] as Map<String, dynamic>)['dailyLogs'] = ['not', 'a', 'map'];
      expectFailure(
        jsonEncode(badLogs),
        BackupDecodeFailureType.invalidSection,
        'The file is damaged',
      );

      final badLogDate = _sampleJsonMap();
      (badLogDate['data'] as Map<String, dynamic>)['dailyLogs'] = {
        '2026-02-30': {'am': <int>[], 'pm': <int>[], 'done': false},
      };
      expectFailure(
        jsonEncode(badLogDate),
        BackupDecodeFailureType.invalidSection,
        'The file is damaged',
      );

      final badReminderTime = _sampleJsonMap();
      ((badReminderTime['data'] as Map<String, dynamic>)['reminderSettings']
          as Map<String, dynamic>)['morningTime'] = {'hour': 25, 'minute': 0};
      expectFailure(
        jsonEncode(badReminderTime),
        BackupDecodeFailureType.invalidSection,
        'The file is damaged',
      );

      final badPausedDates = _sampleJsonMap();
      (badPausedDates['data'] as Map<String, dynamic>)['pausedDates'] = [
        'not-a-date',
      ];
      expectFailure(
        jsonEncode(badPausedDates),
        BackupDecodeFailureType.invalidSection,
        'The file is damaged',
      );
    });

    test('product with unknown enum value or bad fields fails with invalidProduct',
        () {
      // Unknown ProductType
      final badType = _sampleJsonMap();
      ((badType['data'] as Map<String, dynamic>)['products'] as List).first['type'] =
          'essence';
      expectFailure(
        jsonEncode(badType),
        BackupDecodeFailureType.invalidProduct,
        'The file is damaged',
      );

      // Unknown UseTime
      final badUseTime = _sampleJsonMap();
      ((badUseTime['data'] as Map<String, dynamic>)['products'] as List)
          .first['useTime'] = 'noon';
      expectFailure(
        jsonEncode(badUseTime),
        BackupDecodeFailureType.invalidProduct,
        'The file is damaged',
      );

      // Unknown ActiveIngredient
      final badActive = _sampleJsonMap();
      ((badActive['data'] as Map<String, dynamic>)['products'] as List)
          .first['actives'] = ['unknownActive'];
      expectFailure(
        jsonEncode(badActive),
        BackupDecodeFailureType.invalidProduct,
        'The file is damaged',
      );

      // Unknown ExpiryReminder
      final badReminder = _sampleJsonMap();
      ((badReminder['data'] as Map<String, dynamic>)['products'] as List)
          .first['expiryReminder'] = '3 days before';
      expectFailure(
        jsonEncode(badReminder),
        BackupDecodeFailureType.invalidProduct,
        'The file is damaged',
      );

      // Non-int id
      final badId = _sampleJsonMap();
      ((badId['data'] as Map<String, dynamic>)['products'] as List).first['id'] =
          'abc';
      expectFailure(
        jsonEncode(badId),
        BackupDecodeFailureType.invalidProduct,
        'The file is damaged',
      );

      // Empty name
      final emptyName = _sampleJsonMap();
      ((emptyName['data'] as Map<String, dynamic>)['products'] as List)
          .first['name'] = '   ';
      expectFailure(
        jsonEncode(emptyName),
        BackupDecodeFailureType.invalidProduct,
        'The file is damaged',
      );
    });

    test('invalid routineConfig rejects the entire backup with invalidSection',
        () {
      const badConfigs = <dynamic>[
        null,
        '2-1-1',
        <String, dynamic>{},
        {'retinolNights': 2, 'ahaNights': 1},
        {'retinolNights': '2', 'ahaNights': 1, 'maskNights': 1},
        {'retinolNights': -1, 'ahaNights': 1, 'maskNights': 1},
        {'retinolNights': 4, 'ahaNights': 0, 'maskNights': 0},
        {'retinolNights': 0, 'ahaNights': 4, 'maskNights': 0},
        {'retinolNights': 3, 'ahaNights': 3, 'maskNights': 2},
        {'retinolNights': 3, 'ahaNights': 2, 'maskNights': 3},
        {'retinolNights': 0, 'ahaNights': 0, 'maskNights': 8},
        {'retinolNights': 2, 'ahaNights': 1, 'maskNights': -1},
        {
          'retinolNights': 2,
          'ahaNights': 1,
          'maskNights': 1,
          'bufferRetinol': 'true',
        },
        {
          'retinolNights': 2,
          'ahaNights': 1,
          'maskNights': 1,
          'bufferRetinol': 1,
        },
        {
          'retinolNights': 2,
          'ahaNights': 1,
          'maskNights': 1,
          'bufferRetinol': null,
        },
      ];

      for (final bad in badConfigs) {
        final json = _sampleJsonMap();
        (json['data'] as Map<String, dynamic>)['routineConfig'] = bad;
        expectFailure(
          jsonEncode(json),
          BackupDecodeFailureType.invalidSection,
          'The file is damaged',
        );
      }
    });

    test('invalid dayOverrides rejects the entire backup with invalidSection',
        () {
      const badOverrides = <dynamic>[
        null,
        'not-a-map',
        ['2026-12-02'],
        {'not-a-date': {'night': 'skip_slot'}},
        {'2026-02-30': {'night': 'skip_slot'}},
        {'2026-12-02': <String, dynamic>{}},
        {'2026-12-02': {'evening': 'skip_slot'}},
        {'2026-12-02': {'night': 'unknown_override'}},
        {'2026-12-02': {'morning': 'swap_rest'}},
        {'2026-12-02': {'morning': 'swap_retinol'}},
        {'2026-12-02': {'morning': 'swap_aha'}},
        {'2026-12-02': {'morning': 'swap_mask'}},
        {'2026-12-02': {'night': 123}},
      ];

      for (final bad in badOverrides) {
        final json = _sampleJsonMap();
        (json['data'] as Map<String, dynamic>)['dayOverrides'] = bad;
        expectFailure(
          jsonEncode(json),
          BackupDecodeFailureType.invalidSection,
          'The file is damaged',
        );
      }
    });

    test('invalid irritationMode rejects the entire backup with invalidSection',
        () {
      const badModes = <dynamic>[
        null,
        'active',
        <String, dynamic>{},
        {
          'startDate': '2026-02-30',
          'endDate': '2026-03-03',
          'severity': 'mild',
          'gentleRestart': true,
        },
        {
          'startDate': '2026-12-05',
          'endDate': '2026-12-04',
          'severity': 'mild',
          'gentleRestart': true,
        },
        {
          'startDate': '2026-12-01',
          'endDate': '2026-12-31', // 31 days (> 30)
          'severity': 'strong',
          'gentleRestart': true,
        },
        {
          'startDate': '2026-12-01',
          'endDate': '2026-12-07',
          'severity': 'severe',
          'gentleRestart': true,
        },
        {
          'startDate': '2026-12-01',
          'endDate': '2026-12-07',
          'severity': 'mild',
          'gentleRestart': 1,
        },
      ];

      for (final bad in badModes) {
        final json = _sampleJsonMap();
        (json['data'] as Map<String, dynamic>)['irritationMode'] = bad;
        expectFailure(
          jsonEncode(json),
          BackupDecodeFailureType.invalidSection,
          'The file is damaged',
        );
      }
    });

    test('validates product ids: range 1..2147482999, uniqueness, and int type',
        () {
      // Valid boundary IDs: 1 and 2147482999
      final validBoundaries = _sampleJsonMap();
      final products =
          (validBoundaries['data'] as Map<String, dynamic>)['products'] as List;
      products[0]['id'] = 1;
      products[1]['id'] = 2147482999;
      final okResult = BackupCodec.decode(jsonEncode(validBoundaries));
      expect(okResult, isA<BackupDecodeSuccess>());
      final decodedProducts = (okResult as BackupDecodeSuccess).data.products;
      expect(decodedProducts[0].id, 1);
      expect(decodedProducts[1].id, 2147482999);

      // Invalid IDs: 0, -1, 2147483000 (reserved), string, null
      for (final badId in <dynamic>[0, -1, 2147483000, '101', null]) {
        final json = _sampleJsonMap();
        ((json['data'] as Map<String, dynamic>)['products'] as List)
            .first['id'] = badId;
        expectFailure(
          jsonEncode(json),
          BackupDecodeFailureType.invalidProduct,
          'The file is damaged',
        );
      }

      // Duplicate IDs inside the same backup
      final dupJson = _sampleJsonMap();
      final dupProducts =
          (dupJson['data'] as Map<String, dynamic>)['products'] as List;
      dupProducts[1]['id'] = dupProducts[0]['id'];
      final dupResult = BackupCodec.decode(jsonEncode(dupJson));
      expect(dupResult, isA<BackupDecodeError>());
      final failure = (dupResult as BackupDecodeError).failure;
      expect(failure.type, BackupDecodeFailureType.invalidProduct);
      expect(failure.detail, contains('Duplicate'));
    });

    test('SkinCareProduct.generateId stays within 1..2147482999 and avoids duplicates',
        () {
      final generated = <int>{};
      for (var i = 0; i < 50; i++) {
        final id = SkinCareProduct.generateId(existingIds: generated);
        expect(SkinCareProduct.isValidId(id), isTrue);
        expect(generated.add(id), isTrue);
      }

      // Explicitly block the next few sequential IDs and verify generateId skips them.
      final last = generated.last;
      final blocked = <int>{
        for (var offset = 0; offset < 5; offset++)
          ((last + offset - 1) % SkinCareProduct.maxProductId) + 1,
      };
      final skipped = SkinCareProduct.generateId(existingIds: blocked);
      expect(SkinCareProduct.isValidId(skipped), isTrue);
      expect(blocked.contains(skipped), isFalse);
    });

    test('validates optional product note (old backups, 80 chars, wrong type, 81 chars)',
        () {
      // Old-format backup without note on any product imports cleanly as null.
      final oldFormat = _sampleJsonMap();
      for (final p in (oldFormat['data'] as Map<String, dynamic>)['products']
          as List) {
        (p as Map<String, dynamic>).remove('note');
      }
      final oldResult = BackupCodec.decode(jsonEncode(oldFormat));
      expect(oldResult, isA<BackupDecodeSuccess>());
      for (final product in (oldResult as BackupDecodeSuccess).data.products) {
        expect(product.note, isNull);
      }

      // 80-char note and whitespace-trimmed note import cleanly.
      final maxNote = 'n' * SkinCareProduct.maxNoteLength;
      final validJson = _sampleJsonMap();
      final validProducts =
          (validJson['data'] as Map<String, dynamic>)['products'] as List;
      validProducts[0]['note'] = maxNote;
      validProducts[1]['note'] = '  wait 2 min  ';
      validProducts[2]['note'] = '';
      final okResult = BackupCodec.decode(jsonEncode(validJson));
      expect(okResult, isA<BackupDecodeSuccess>());
      final decodedProducts = (okResult as BackupDecodeSuccess).data.products;
      expect(decodedProducts[0].note, maxNote);
      expect(decodedProducts[1].note, 'wait 2 min');
      expect(decodedProducts[2].note, isNull);

      // Wrong type or 81+ characters reject the entire backup with invalidProduct.
      final badNotes = <dynamic>[
        null,
        123,
        true,
        ['wait'],
        'x' * (SkinCareProduct.maxNoteLength + 1),
      ];
      for (final bad in badNotes) {
        final json = _sampleJsonMap();
        ((json['data'] as Map<String, dynamic>)['products'] as List)
            .first['note'] = bad;
        expectFailure(
          jsonEncode(json),
          BackupDecodeFailureType.invalidProduct,
          'The file is damaged',
        );
      }
    });

    test(
        'fully populated round-trip equality and hashCode catch every dropped or mutated field',
        () {
      final fullProduct = SkinCareProduct(
        id: 777,
        name: 'Complete Serum',
        type: ProductType.treatment,
        useTime: UseTime.pm,
        actives: const {
          ActiveIngredient.retinol,
          ActiveIngredient.niacinamide,
        },
        openedDate: DateTime(2026, 11, 1),
        expiryDate: DateTime(2027, 5, 1),
        expiryReminder: ExpiryReminder.twoWeeksBefore,
        note: 'Pea size on dry skin',
        rating: 5,
        waitMinutes: 3,
        testing: true,
        status: ProductStatus.paused,
        priceCents: 6850,
        purchasedOn: DateTime(2026, 10, 20),
        concentration: '0.5%',
        paoMonths: 12,
        pinnedWeekdays: const {DateTime.monday, DateTime.thursday},
        stepOrderLock: 2,
        volumeMl: 30,
        photoPath: '/data/user/0/com.example.am_pm/files/photos/p1.jpg',
        emptyCount: 3,
        zone: BodyZone.neckChest,
      );

      final fullBackup = BackupData(
        exportedAt: DateTime(2026, 12, 12, 9, 30, 0),
        appVersion: '1.20.1+31',
        products: [fullProduct],
        dailyLogs: {
          '2026-12-11': const DailyLogRecord(
            amCheckedIds: {777},
            pmCheckedIds: {777},
            done: true,
            skipReason: 'Tired',
            skinCheckIn: {'Calm', 'Dry'},
          ),
        },
        reminderSettings: const ReminderSettings(
          morningEnabled: true,
          morningTime: ReminderTime(hour: 7, minute: 15),
          nightEnabled: true,
          nightTime: ReminderTime(hour: 21, minute: 45),
          pausedDates: {'2026-12-10'},
          weekendTimesEnabled: true,
          weekendMorningTime: ReminderTime(hour: 9, minute: 0),
          weekendNightTime: ReminderTime(hour: 22, minute: 30),
          quietHoursEnabled: true,
          quietHoursStart: ReminderTime(hour: 23, minute: 0),
          quietHoursEnd: ReminderTime(hour: 6, minute: 30),
          followUpEnabled: true,
          sunscreenReapplyEnabled: true,
          sunscreenReapplyTime: ReminderTime(hour: 13, minute: 0),
          streakReminderEnabled: true,
          streakReminderTime: ReminderTime(hour: 22, minute: 0),
        ),
        themeMode: 'dark',
        routineConfig: const RoutineConfig(
          retinolNightsPerWeek: 2,
          ahaNightsPerWeek: 1,
          maskNightsPerWeek: 1,
          bufferRetinol: true,
        ),
        dayOverrides: const {
          '2026-12-12': DaySlotOverrides(night: SlotOverride.swapRest),
        },
        irritationMode: IrritationMode(
          startDate: DateTime(2026, 12, 12),
          endDate: DateTime(2026, 12, 15),
          severity: IrritationSeverity.moderate,
          gentleRestart: true,
        ),
        avoidList: const ['fragrance', 'essential oil'],
        skinDiary: [
          SkinDiaryEntry(
            id: 'diary_full',
            date: DateTime(2026, 12, 12),
            photoPath: '/data/user/0/com.example.am_pm/files/photos/d1.jpg',
            zones: const ['Full face', 'Cheeks'],
            note: 'Looking calm',
          ),
        ],
        wishlist: [
          WishlistItem(
            id: 'wish_full',
            name: 'Azelaic Cream',
            type: ProductType.treatment,
            useTime: UseTime.both,
            actives: const {ActiveIngredient.azelaicAcid},
            ingredientsText: 'Aqua, Azelaic Acid, Glycerin',
          ),
        ],
        routineTemplates: const [
          RoutineTemplate(
            id: 'tpl_full',
            name: 'Winter calm',
            description: 'Low active winter week',
            config: RoutineConfig(
              retinolNightsPerWeek: 1,
              ahaNightsPerWeek: 0,
              maskNightsPerWeek: 2,
              bufferRetinol: true,
            ),
          ),
        ],
        ingredientNotes: const {'retinol': 'Use on dry skin'},
      );

      final encoded = BackupCodec.encode(fullBackup);
      final decodedResult = BackupCodec.decode(encoded);
      expect(decodedResult, isA<BackupDecodeSuccess>());
      final decoded = (decodedResult as BackupDecodeSuccess).data;
      expect(decoded, equals(fullBackup));
      expect(decoded.hashCode, equals(fullBackup.hashCode));

      // Mutate/drop one field at a time in the encoded JSON and prove
      // decoded != fullBackup for every single product & top-level field.
      final mutations = <String, void Function(Map<String, dynamic> data)>{
        'product.name': (d) => (d['products'] as List).first['name'] = 'Other',
        'product.type': (d) =>
            (d['products'] as List).first['type'] = ProductType.serum.name,
        'product.useTime': (d) =>
            (d['products'] as List).first['useTime'] = UseTime.am.name,
        'product.actives': (d) =>
            (d['products'] as List).first['actives'] = <String>[],
        'product.openedDate': (d) =>
            (d['products'] as List).first.remove('openedDate'),
        'product.expiryDate': (d) {
          final p = (d['products'] as List).first as Map<String, dynamic>;
          p.remove('expiryDate');
          p.remove('expiryReminder');
        },
        'product.expiryReminder': (d) =>
            (d['products'] as List).first.remove('expiryReminder'),
        'product.note': (d) => (d['products'] as List).first.remove('note'),
        'product.rating': (d) => (d['products'] as List).first.remove('rating'),
        'product.waitMinutes': (d) =>
            (d['products'] as List).first.remove('waitMinutes'),
        'product.testing': (d) =>
            (d['products'] as List).first.remove('testing'),
        'product.status': (d) => (d['products'] as List).first.remove('status'),
        'product.priceCents': (d) =>
            (d['products'] as List).first.remove('priceCents'),
        'product.purchasedOn': (d) =>
            (d['products'] as List).first.remove('purchasedOn'),
        'product.concentration': (d) =>
            (d['products'] as List).first.remove('concentration'),
        'product.paoMonths': (d) =>
            (d['products'] as List).first.remove('paoMonths'),
        'product.pinnedWeekdays': (d) =>
            (d['products'] as List).first.remove('pinnedWeekdays'),
        'product.stepOrderLock': (d) =>
            (d['products'] as List).first.remove('stepOrderLock'),
        'product.volumeMl': (d) =>
            (d['products'] as List).first.remove('volumeMl'),
        'product.photoPath': (d) =>
            (d['products'] as List).first.remove('photoPath'),
        'product.emptyCount': (d) =>
            (d['products'] as List).first.remove('emptyCount'),
        'product.zone': (d) => (d['products'] as List).first.remove('zone'),
        'skinDiary': (d) => d.remove('skinDiary'),
        'skinDiary.photoPath': (d) =>
            (d['skinDiary'] as List).first.remove('photoPath'),
        'skinDiary.zones': (d) =>
            (d['skinDiary'] as List).first.remove('zones'),
        'skinDiary.note': (d) => (d['skinDiary'] as List).first.remove('note'),
        'wishlist': (d) => d.remove('wishlist'),
        'wishlist.ingredientsText': (d) =>
            (d['wishlist'] as List).first.remove('ingredientsText'),
        'routineTemplates': (d) => d.remove('routineTemplates'),
        'routineTemplates.description': (d) =>
            (d['routineTemplates'] as List).first['description'] = 'Changed',
        'ingredientNotes': (d) => d.remove('ingredientNotes'),
        'ingredientNotes.value': (d) =>
            (d['ingredientNotes'] as Map)['retinol'] = 'Changed note',
        'avoidList': (d) => d.remove('avoidList'),
        'irritationMode': (d) => d.remove('irritationMode'),
        'dayOverrides': (d) => d.remove('dayOverrides'),
        'routineConfig': (d) => d.remove('routineConfig'),
      };

      for (final entry in mutations.entries) {
        final copy = jsonDecode(encoded) as Map<String, dynamic>;
        entry.value(copy['data'] as Map<String, dynamic>);
        final mutatedResult = BackupCodec.decode(jsonEncode(copy));
        expect(
          mutatedResult,
          isA<BackupDecodeSuccess>(),
          reason: 'Mutated JSON for ${entry.key} should still decode',
        );
        final mutated = (mutatedResult as BackupDecodeSuccess).data;
        expect(
          mutated == fullBackup,
          isFalse,
          reason: 'Dropping/mutating ${entry.key} must make BackupData unequal',
        );
      }
    });

    test('enforces list caps on skinDiary (200), wishlist (50), and routineTemplates (20)',
        () {
      Map<String, dynamic> diaryItem(int i) => SkinDiaryEntry(
            id: 'd_$i',
            date: DateTime(2026, 12, 1),
            note: 'Entry $i',
          ).toJson();

      Map<String, dynamic> wishlistItem(int i) => WishlistItem(
            id: 'w_$i',
            name: 'Wish $i',
            type: ProductType.serum,
            useTime: UseTime.both,
          ).toJson();

      Map<String, dynamic> templateItem(int i) => RoutineTemplate(
            id: 't_$i',
            name: 'Template $i',
            description: 'Desc $i',
            config: RoutineConfig.defaults,
          ).toJson();

      // Exact cap succeeds for all three lists.
      final atCap = _sampleJsonMap();
      final atCapData = atCap['data'] as Map<String, dynamic>;
      atCapData['skinDiary'] =
          List.generate(SkinDiaryEntry.maxEntries, diaryItem);
      atCapData['wishlist'] = List.generate(WishlistItem.maxItems, wishlistItem);
      atCapData['routineTemplates'] =
          List.generate(RoutineTemplate.maxCustomTemplates, templateItem);
      final ok = BackupCodec.decode(jsonEncode(atCap));
      expect(ok, isA<BackupDecodeSuccess>());
      final okData = (ok as BackupDecodeSuccess).data;
      expect(okData.skinDiary.length, SkinDiaryEntry.maxEntries);
      expect(okData.wishlist.length, WishlistItem.maxItems);
      expect(okData.routineTemplates.length, RoutineTemplate.maxCustomTemplates);

      // cap + 1 rejects with invalidSection for each list independently.
      final overDiary = _sampleJsonMap();
      (overDiary['data'] as Map<String, dynamic>)['skinDiary'] =
          List.generate(SkinDiaryEntry.maxEntries + 1, diaryItem);
      expectFailure(
        jsonEncode(overDiary),
        BackupDecodeFailureType.invalidSection,
        'The file is damaged',
      );

      final overWishlist = _sampleJsonMap();
      (overWishlist['data'] as Map<String, dynamic>)['wishlist'] =
          List.generate(WishlistItem.maxItems + 1, wishlistItem);
      expectFailure(
        jsonEncode(overWishlist),
        BackupDecodeFailureType.invalidSection,
        'The file is damaged',
      );

      final overTemplates = _sampleJsonMap();
      (overTemplates['data'] as Map<String, dynamic>)['routineTemplates'] =
          List.generate(RoutineTemplate.maxCustomTemplates + 1, templateItem);
      expectFailure(
        jsonEncode(overTemplates),
        BackupDecodeFailureType.invalidSection,
        'The file is damaged',
      );
    });
  });
}
