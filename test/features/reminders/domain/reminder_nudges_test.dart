import 'dart:convert';

import 'package:am_pm/cores/utils/session_manager.dart';
import 'package:am_pm/features/backup/domain/backup_codec.dart';
import 'package:am_pm/features/daily_log/presentation/notifiers/daily_log_notifier.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/reminders/domain/reminder_settings.dart';
import 'package:am_pm/features/reminders/domain/routine_notification_actions.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryStore implements KeyValueStore {
  final Map<String, dynamic> _data = {};

  @override
  dynamic getRaw(String key) => _data[key];

  @override
  Iterable<dynamic> get keys => _data.keys;

  @override
  Future<void> putRaw(String key, dynamic value) async {
    _data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    _data.remove(key);
  }
}

void main() {
  group('ReminderSettings optional nudge fields & BackupCodec', () {
    test('default settings omit optional nudge keys from JSON', () {
      const settings = ReminderSettings();
      expect(settings.followUpEnabled, isFalse);
      expect(settings.sunscreenReapplyEnabled, isFalse);
      expect(
        settings.sunscreenReapplyTime,
        const ReminderTime(hour: 13, minute: 0),
      );
      expect(settings.streakReminderEnabled, isFalse);
      expect(
        settings.streakReminderTime,
        const ReminderTime(hour: 22, minute: 0),
      );

      final json = settings.toJson();
      expect(json.containsKey('followUpEnabled'), isFalse);
      expect(json.containsKey('sunscreenReapplyEnabled'), isFalse);
      expect(json.containsKey('sunscreenReapplyTime'), isFalse);
      expect(json.containsKey('streakReminderEnabled'), isFalse);
      expect(json.containsKey('streakReminderTime'), isFalse);
    });

    test('round-trips enabled nudge fields through JSON and BackupCodec', () {
      const settings = ReminderSettings(
        morningEnabled: true,
        followUpEnabled: true,
        sunscreenReapplyEnabled: true,
        sunscreenReapplyTime: ReminderTime(hour: 12, minute: 30),
        streakReminderEnabled: true,
        streakReminderTime: ReminderTime(hour: 21, minute: 45),
      );

      final encoded = BackupCodec.encode(
        BackupData(
          exportedAt: DateTime(2026, 12, 7, 10, 0),
          appVersion: '1.16.0',
          products: const [],
          dailyLogs: const {},
          reminderSettings: settings,
          themeMode: 'system',
        ),
      );
      final decoded = BackupCodec.decode(encoded);
      expect(decoded, isA<BackupDecodeSuccess>());
      final restored = (decoded as BackupDecodeSuccess).data.reminderSettings;
      expect(restored, settings);
    });

    test('BackupCodec rejects malformed optional nudge fields', () {
      final raw = jsonDecode(
        BackupCodec.encode(
          BackupData(
            exportedAt: DateTime(2026, 12, 7, 10, 0),
            appVersion: '1.16.0',
            products: const [],
            dailyLogs: const {},
            reminderSettings: const ReminderSettings(),
            themeMode: 'system',
          ),
        ),
      ) as Map<String, dynamic>;
      final data = raw['data'] as Map<String, dynamic>;
      (data['reminderSettings'] as Map<String, dynamic>)['followUpEnabled'] =
          'yes';

      final result = BackupCodec.decode(jsonEncode(raw));
      expect(result, isA<BackupDecodeError>());
    });
  });

  group('Notification ID disjointness', () {
    test('new nudge IDs stay in reserved band and do not collide with existing IDs', () {
      final existing = <int>{
        ...ReminderMessageBuilder.allReminderIds(),
        RoutineNotificationActions.snoozeNotificationId(WidgetSlot.morning),
        RoutineNotificationActions.snoozeNotificationId(WidgetSlot.night),
        ...RoutineNotificationActions.allOverrideOneShotIds(),
        ...RoutineNotificationActions.allIrritationOneShotIds(),
      };
      final added = <int>[
        ...RoutineNotificationActions.allFollowUpIds(),
        RoutineNotificationActions.sunscreenReapplyNotificationId,
        RoutineNotificationActions.streakReminderNotificationId,
      ];

      expect(added.toSet().length, added.length);
      for (final id in added) {
        expect(id, greaterThan(SkinCareProduct.maxProductId));
        expect(existing.contains(id), isFalse);
      }
    });
  });

  group('AMPM-045 Follow-up nudge scheduling', () {
    test('schedules 30 minutes after slot time when enabled and unchecked', () {
      final fireAt = RoutineNotificationActions.computeFollowUpFireTime(
        slotEnabled: true,
        followUpEnabled: true,
        isPaused: false,
        isSlotSkippedToday: false,
        isSlotDoneToday: false,
        hasStepsToday: true,
        slotTime: const ReminderTime(hour: 7, minute: 30),
        now: DateTime(2026, 12, 7, 7, 45),
      );
      expect(fireAt, DateTime(2026, 12, 7, 8, 0));
    });

    test('returns null when slot is done, skipped, paused, disabled, or past', () {
      final now = DateTime(2026, 12, 7, 7, 45);
      const time = ReminderTime(hour: 7, minute: 30);

      expect(
        RoutineNotificationActions.computeFollowUpFireTime(
          slotEnabled: true,
          followUpEnabled: true,
          isPaused: false,
          isSlotSkippedToday: false,
          isSlotDoneToday: true,
          hasStepsToday: true,
          slotTime: time,
          now: now,
        ),
        isNull,
      );
      expect(
        RoutineNotificationActions.computeFollowUpFireTime(
          slotEnabled: true,
          followUpEnabled: true,
          isPaused: false,
          isSlotSkippedToday: true,
          isSlotDoneToday: false,
          hasStepsToday: true,
          slotTime: time,
          now: now,
        ),
        isNull,
      );
      expect(
        RoutineNotificationActions.computeFollowUpFireTime(
          slotEnabled: true,
          followUpEnabled: true,
          isPaused: false,
          isSlotSkippedToday: false,
          isSlotDoneToday: false,
          hasStepsToday: true,
          slotTime: time,
          now: DateTime(2026, 12, 7, 8, 1),
        ),
        isNull,
      );
    });
  });

  group('AMPM-047 Midday sunscreen reapply scheduling', () {
    test('schedules today when before time, tomorrow when past, and respects pause', () {
      const spfTime = ReminderTime(hour: 13, minute: 0);

      expect(
        RoutineNotificationActions.computeSunscreenReapplyFireTime(
          enabled: false,
          time: spfTime,
          now: DateTime(2026, 12, 7, 10, 0),
        ),
        isNull,
      );
      expect(
        RoutineNotificationActions.computeSunscreenReapplyFireTime(
          enabled: true,
          time: spfTime,
          now: DateTime(2026, 12, 7, 10, 0),
        ),
        DateTime(2026, 12, 7, 13, 0),
      );
      expect(
        RoutineNotificationActions.computeSunscreenReapplyFireTime(
          enabled: true,
          time: spfTime,
          now: DateTime(2026, 12, 7, 13, 5),
        ),
        DateTime(2026, 12, 8, 13, 0),
      );
      expect(
        RoutineNotificationActions.computeSunscreenReapplyFireTime(
          enabled: true,
          time: spfTime,
          now: DateTime(2026, 12, 7, 10, 0),
          pausedUntil: DateTime(2026, 12, 10),
        ),
        DateTime(2026, 12, 10, 13, 0),
      );
    });
  });

  group('AMPM-048 Evening streak check-in scheduling', () {
    test('schedules today when enabled and incomplete, and suppresses when done or skipped', () {
      const streakTime = ReminderTime(hour: 22, minute: 0);
      final now = DateTime(2026, 12, 7, 18, 0);

      expect(
        RoutineNotificationActions.computeStreakReminderFireTime(
          enabled: true,
          isPaused: false,
          isTodayDone: false,
          isTodayFullySkipped: false,
          hasAnyStepsToday: true,
          time: streakTime,
          now: now,
        ),
        DateTime(2026, 12, 7, 22, 0),
      );
      expect(
        RoutineNotificationActions.computeStreakReminderFireTime(
          enabled: true,
          isPaused: false,
          isTodayDone: true,
          isTodayFullySkipped: false,
          hasAnyStepsToday: true,
          time: streakTime,
          now: now,
        ),
        isNull,
      );
      expect(
        RoutineNotificationActions.computeStreakReminderFireTime(
          enabled: true,
          isPaused: false,
          isTodayDone: false,
          isTodayFullySkipped: true,
          hasAnyStepsToday: true,
          time: streakTime,
          now: now,
        ),
        isNull,
      );
    });
  });

  group('DailyLogNotifier auto-cancels follow-up and streak prompts', () {
    test('checking off the last step cancels follow-up and streak prompt IDs', () async {
      final cancelledIds = <int>[];
      final notifier = DailyLogNotifier(
        SessionManager(store: _InMemoryStore()),
        cancelNotification: (id) async => cancelledIds.add(id),
      );
      final cleanser = SkinCareProduct(
        id: 1,
        name: 'Gentle Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.am,
      );
      final dayRoutine = DayRoutine(
        am: [RoutineStep(product: cleanser, type: cleanser.type)],
        pm: const [],
        pmLabel: 'Rest night',
      );

      final ok = await notifier.toggleStep(
        date: DateTime.now(),
        isMorning: true,
        productId: 1,
        dayRoutine: dayRoutine,
      );

      expect(ok, isTrue);
      expect(
        cancelledIds,
        contains(
          RoutineNotificationActions.followUpNotificationId(WidgetSlot.morning),
        ),
      );
      expect(
        cancelledIds,
        contains(RoutineNotificationActions.streakReminderNotificationId),
      );
    });
  });
}
