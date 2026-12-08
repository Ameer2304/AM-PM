import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/routine/domain/routine_engine.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';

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

List<SkinCareProduct> _sampleShelf() {
  return [
    _product(id: 1, name: 'Gentle Cleanser', type: ProductType.cleanser),
    _product(id: 2, name: 'Hydrating Toner', type: ProductType.toner),
    _product(
      id: 3,
      name: 'Niacinamide Serum',
      type: ProductType.serum,
      actives: const {ActiveIngredient.niacinamide},
    ),
    _product(
      id: 4,
      name: 'Retinol Treatment',
      type: ProductType.treatment,
      useTime: UseTime.pm,
      actives: const {ActiveIngredient.retinol},
    ),
    _product(id: 5, name: 'Centella Moisturizer', type: ProductType.moisturizer),
    _product(
      id: 6,
      name: 'Daily Sunscreen',
      type: ProductType.sunscreen,
      useTime: UseTime.am,
    ),
  ];
}

void main() {
  // Monday 2026-12-07 (Retinol night in default RoutineConfig)
  final mondayMorning = DateTime(2026, 12, 7, 8, 30);
  final mondayJustBeforeCutoff = DateTime(2026, 12, 7, 14, 59);
  final mondayAtCutoff = DateTime(2026, 12, 7, 15, 0);
  final mondayAfterCutoff = DateTime(2026, 12, 7, 21, 15);

  group('WidgetSummaryBuilder.slotForTime', () {
    test('returns morning before 15:00 local time', () {
      expect(
        WidgetSummaryBuilder.slotForTime(DateTime(2026, 12, 7, 0, 0)),
        WidgetSlot.morning,
      );
      expect(
        WidgetSummaryBuilder.slotForTime(mondayMorning),
        WidgetSlot.morning,
      );
      expect(
        WidgetSummaryBuilder.slotForTime(mondayJustBeforeCutoff),
        WidgetSlot.morning,
      );
    });

    test('returns night at exactly 15:00 local time', () {
      expect(
        WidgetSummaryBuilder.slotForTime(mondayAtCutoff),
        WidgetSlot.night,
      );
    });

    test('returns night after 15:00 local time', () {
      expect(
        WidgetSummaryBuilder.slotForTime(DateTime(2026, 12, 7, 15, 1)),
        WidgetSlot.night,
      );
      expect(
        WidgetSummaryBuilder.slotForTime(mondayAfterCutoff),
        WidgetSlot.night,
      );
      expect(
        WidgetSummaryBuilder.slotForTime(DateTime(2026, 12, 7, 23, 59)),
        WidgetSlot.night,
      );
    });
  });

  group('WidgetSummaryBuilder.formatStreakText', () {
    test('uses singular day for 1 and plural days otherwise', () {
      expect(WidgetSummaryBuilder.formatStreakText(0), 'Streak: 0 days');
      expect(WidgetSummaryBuilder.formatStreakText(1), 'Streak: 1 day');
      expect(WidgetSummaryBuilder.formatStreakText(7), 'Streak: 7 days');
    });
  });

  group('WidgetSummaryBuilder.buildSlotSummary', () {
    test('builds Morning summary before 15:00 with first 3 step names', () {
      final plan = RoutineEngine.generate(_sampleShelf(), today: mondayMorning);

      final summary = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: const {},
        now: mondayMorning,
      );

      expect(summary.slot, WidgetSlot.morning);
      expect(summary.slotName, 'Morning');
      expect(summary.stepCount, 5);
      expect(summary.stepCountText, '5 steps');
      expect(summary.stepNames, [
        'Gentle Cleanser',
        'Hydrating Toner',
        'Niacinamide Serum',
      ]);
      expect(summary.isDone, isFalse);
      expect(summary.isBlocked, isFalse);
      expect(summary.emptyMessage, isNull);
      expect(summary.streak, 0);
      expect(summary.streakText, 'Streak: 0 days');
    });

    test('builds Night summary at and after 15:00 with first 3 step names', () {
      final plan = RoutineEngine.generate(_sampleShelf(), today: mondayAtCutoff);

      final atCutoff = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: const {},
        now: mondayAtCutoff,
      );
      final afterCutoff = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: const {},
        now: mondayAfterCutoff,
      );

      for (final summary in [atCutoff, afterCutoff]) {
        expect(summary.slot, WidgetSlot.night);
        expect(summary.slotName, 'Night');
        expect(summary.stepCount, 5);
        expect(summary.stepNames, [
          'Gentle Cleanser',
          'Hydrating Toner',
          'Niacinamide Serum',
        ]);
        expect(summary.isDone, isFalse);
        expect(summary.isBlocked, isFalse);
      }
    });

    test('shows singular step count when slot has 1 step', () {
      final singleProduct = [
        _product(
          id: 1,
          name: 'Daily Sunscreen',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];
      final plan = RoutineEngine.generate(singleProduct, today: mondayMorning);

      final summary = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: const {},
        now: mondayMorning,
      );

      expect(summary.stepCount, 1);
      expect(summary.stepCountText, '1 step');
      expect(summary.stepNames, ['Daily Sunscreen']);
      expect(summary.isBlocked, isFalse);
    });

    test('marks slot done and shows streak text when all slot steps checked', () {
      final plan = RoutineEngine.generate(_sampleShelf(), today: mondayMorning);
      final amIds = plan.forDate(mondayMorning).am.map((s) => s.product.id).toSet();
      final pmIds = plan.forDate(mondayMorning).pm.map((s) => s.product.id).toSet();

      final logs = {
        '2026-12-05': const DailyLogRecord(done: true),
        '2026-12-06': const DailyLogRecord(done: true),
        '2026-12-07': DailyLogRecord(
          amCheckedIds: amIds,
          pmCheckedIds: pmIds,
          done: true,
        ),
      };

      final amSummary = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: logs,
        now: mondayMorning,
      );
      expect(amSummary.isDone, isTrue);
      expect(amSummary.streak, 3);
      expect(amSummary.streakText, 'Streak: 3 days');

      final pmSummary = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: logs,
        now: mondayAfterCutoff,
      );
      expect(pmSummary.isDone, isTrue);
      expect(pmSummary.streak, 3);
      expect(pmSummary.streakText, 'Streak: 3 days');
    });

    test('preserves paused-day streak in widget summary', () {
      final plan = RoutineEngine.generate(_sampleShelf(), today: mondayMorning);
      final logs = {
        '2026-12-05': const DailyLogRecord(done: true),
      };

      final summary = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: logs,
        pausedDates: const {'2026-12-06'},
        now: mondayMorning,
      );

      expect(summary.isDone, isFalse);
      expect(summary.streak, 1);
      expect(summary.streakText, 'Streak: 1 day');
    });

    test('handles empty plan with Add products in the app', () {
      final emptyPlan = RoutineEngine.generate(const [], today: mondayMorning);

      final amSummary = WidgetSummaryBuilder.buildSlotSummary(
        plan: emptyPlan,
        logs: const {},
        now: mondayMorning,
      );
      final pmSummary = WidgetSummaryBuilder.buildSlotSummary(
        plan: emptyPlan,
        logs: const {},
        now: mondayAfterCutoff,
      );

      for (final summary in [amSummary, pmSummary]) {
        expect(summary.isBlocked, isTrue);
        expect(summary.isDone, isFalse);
        expect(summary.stepCount, 0);
        expect(summary.stepNames, isEmpty);
        expect(summary.emptyMessage, 'Add products in the app');
      }
    });

    test('handles blocked plan when all products are expired', () {
      final expiredOnly = [
        _product(
          id: 1,
          name: 'Old Cleanser',
          type: ProductType.cleanser,
          expiryDate: DateTime(2026, 12, 1),
        ),
      ];
      final plan = RoutineEngine.generate(expiredOnly, today: mondayMorning);

      expect(
        plan.warnings.any((w) => w.code == RoutineWarningCode.expiredProduct),
        isTrue,
      );

      final summary = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: const {},
        now: mondayMorning,
      );

      expect(summary.isBlocked, isTrue);
      expect(summary.isDone, isFalse);
      expect(summary.stepCount, 0);
      expect(summary.emptyMessage, 'Add products in the app');
    });

    test('handles missing weekday entry in RoutinePlan gracefully', () {
      const barePlan = RoutinePlan(days: {}, warnings: []);

      final summary = WidgetSummaryBuilder.buildSlotSummary(
        plan: barePlan,
        logs: const {},
        now: mondayMorning,
      );

      expect(summary.isBlocked, isTrue);
      expect(summary.emptyMessage, 'Add products in the app');
    });

    test('blocks slot that has zero scheduled steps while other slot is valid', () {
      final amOnlyShelf = [
        _product(
          id: 1,
          name: 'Daily Sunscreen',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];
      final plan = RoutineEngine.generate(amOnlyShelf, today: mondayAfterCutoff);

      final pmSummary = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: const {},
        now: mondayAfterCutoff,
      );

      expect(pmSummary.slot, WidgetSlot.night);
      expect(pmSummary.isBlocked, isTrue);
      expect(pmSummary.emptyMessage, 'Add products in the app');
    });
  });

  group('WidgetSummaryBuilder.markSlotDone', () {
    test('marks AM then PM done and computes full day completion and streak', () {
      final plan = RoutineEngine.generate(_sampleShelf(), today: mondayMorning);
      final dayRoutine = plan.forDate(mondayMorning);

      final afterAm = WidgetSummaryBuilder.markSlotDone(
        logs: const {},
        date: mondayMorning,
        slot: WidgetSlot.morning,
        dayRoutine: dayRoutine,
      );
      final amRecord = afterAm['2026-12-07']!;
      expect(
        amRecord.amCheckedIds,
        dayRoutine.am.map((s) => s.product.id).toSet(),
      );
      expect(amRecord.pmCheckedIds, isEmpty);
      expect(amRecord.done, isFalse);

      final amSummary = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: afterAm,
        now: mondayMorning,
      );
      expect(amSummary.isDone, isTrue);
      expect(amSummary.streak, 0);

      final afterPm = WidgetSummaryBuilder.markSlotDone(
        logs: afterAm,
        date: mondayAfterCutoff,
        slot: WidgetSlot.night,
        dayRoutine: dayRoutine,
      );
      final fullRecord = afterPm['2026-12-07']!;
      expect(
        fullRecord.amCheckedIds,
        dayRoutine.am.map((s) => s.product.id).toSet(),
      );
      expect(
        fullRecord.pmCheckedIds,
        dayRoutine.pm.map((s) => s.product.id).toSet(),
      );
      expect(fullRecord.done, isTrue);

      final pmSummary = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: afterPm,
        now: mondayAfterCutoff,
      );
      expect(pmSummary.isDone, isTrue);
      expect(pmSummary.streak, 1);
      expect(pmSummary.streakText, 'Streak: 1 day');
    });

    test('completes day immediately when only active slot has steps', () {
      final amOnly = [
        _product(
          id: 1,
          name: 'Daily Sunscreen',
          type: ProductType.sunscreen,
          useTime: UseTime.am,
        ),
      ];
      final plan = RoutineEngine.generate(amOnly, today: mondayMorning);
      final dayRoutine = plan.forDate(mondayMorning);

      final updated = WidgetSummaryBuilder.markSlotDone(
        logs: const {},
        date: mondayMorning,
        slot: WidgetSlot.morning,
        dayRoutine: dayRoutine,
      );

      expect(updated['2026-12-07']!.done, isTrue);
      final summary = WidgetSummaryBuilder.buildSlotSummary(
        plan: plan,
        logs: updated,
        now: mondayMorning,
      );
      expect(summary.isDone, isTrue);
      expect(summary.streak, 1);
      expect(summary.streakText, 'Streak: 1 day');
    });

    test('leaves logs unchanged when target slot has no steps', () {
      final emptyPlan = RoutineEngine.generate(const [], today: mondayMorning);
      const original = <String, DailyLogRecord>{};

      final updated = WidgetSummaryBuilder.markSlotDone(
        logs: original,
        date: mondayMorning,
        slot: WidgetSlot.morning,
        dayRoutine: emptyPlan.forDate(mondayMorning),
      );

      expect(identical(updated, original), isTrue);
    });
  });

  group('WidgetDaySnapshot JSON round-trip', () {
    test('serializes and restores AM/PM summaries and selects by time', () {
      final plan = RoutineEngine.generate(_sampleShelf(), today: mondayMorning);
      final snapshot = WidgetSummaryBuilder.buildDaySnapshot(
        plan: plan,
        logs: const {},
        themeMode: 'dark',
        now: mondayMorning,
      );

      final decoded = WidgetDaySnapshot.fromJson(
        jsonDecode(snapshot.toJsonString()) as Map<String, dynamic>,
      );

      expect(decoded.dateKey, '2026-12-07');
      expect(decoded.themeMode, 'dark');
      expect(decoded.summaryForTime(mondayJustBeforeCutoff).slot, WidgetSlot.morning);
      expect(decoded.summaryForTime(mondayAtCutoff).slot, WidgetSlot.night);
      expect(decoded.am.stepNames, hasLength(3));
      expect(decoded.pm.stepNames, hasLength(3));
      expect(decoded.expiringSoonText, WidgetSummaryBuilder.noExpiringSoonMessage);
    });

    test('formats expiringSoonText for upcoming non-finished products (AMPM-066)', () {
      final now = DateTime(2026, 12, 7);
      final products = [
        SkinCareProduct(
          id: 1,
          name: 'Retinol',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          expiryDate: DateTime(2026, 12, 12),
        ),
        SkinCareProduct(
          id: 2,
          name: 'Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
          expiryDate: DateTime(2026, 12, 7),
        ),
        SkinCareProduct(
          id: 3,
          name: 'Serum',
          type: ProductType.serum,
          useTime: UseTime.am,
          expiryDate: DateTime(2026, 12, 20),
        ),
        SkinCareProduct(
          id: 4,
          name: 'Finished Toner',
          type: ProductType.toner,
          useTime: UseTime.pm,
          status: ProductStatus.finished,
          expiryDate: DateTime(2026, 12, 8),
        ),
      ];

      expect(
        WidgetSummaryBuilder.formatExpiringSoonText(products, now),
        'Cleanser (today), Retinol (in 5d) +1 more',
      );
    });
  });
}
