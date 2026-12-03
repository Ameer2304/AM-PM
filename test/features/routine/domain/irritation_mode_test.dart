import 'dart:convert';

import 'package:am_pm/cores/utils/session_manager.dart';
import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/daily_log/domain/streak_calculator.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_engine.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/presentation/notifiers/day_overrides_notifier.dart';
import 'package:am_pm/features/routine/presentation/notifiers/irritation_mode_notifier.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryStore implements KeyValueStore {
  final Map<String, dynamic> data;
  bool throwOnWrite = false;

  _InMemoryStore([Map<String, dynamic>? initial])
      : data = Map<String, dynamic>.from(initial ?? const {});

  @override
  dynamic getRaw(String key) => data[key];

  @override
  Iterable<dynamic> get keys => data.keys.toList();

  @override
  Future<void> putRaw(String key, dynamic value) async {
    if (throwOnWrite) throw StateError('Simulated write failure');
    data[key] = value;
  }

  @override
  Future<void> deleteRaw(String key) async {
    data.remove(key);
  }
}

List<SkinCareProduct> _fullShelf({bool includeStrongMask = false}) {
  return [
    SkinCareProduct(
      id: 1,
      name: 'Gentle Cleanser',
      type: ProductType.cleanser,
      useTime: UseTime.both,
    ),
    SkinCareProduct(
      id: 2,
      name: 'Niacinamide Serum',
      type: ProductType.serum,
      useTime: UseTime.both,
      actives: const {ActiveIngredient.niacinamide},
    ),
    SkinCareProduct(
      id: 3,
      name: 'Retinol Treatment',
      type: ProductType.treatment,
      useTime: UseTime.pm,
      actives: const {ActiveIngredient.retinol},
    ),
    SkinCareProduct(
      id: 4,
      name: 'AHA Toner',
      type: ProductType.toner,
      useTime: UseTime.pm,
      actives: const {ActiveIngredient.aha},
    ),
    SkinCareProduct(
      id: 5,
      name: 'Centella Mask',
      type: ProductType.mask,
      useTime: UseTime.pm,
      actives: const {ActiveIngredient.centella},
    ),
    if (includeStrongMask)
      SkinCareProduct(
        id: 8,
        name: 'AHA Peel Mask',
        type: ProductType.mask,
        useTime: UseTime.pm,
        actives: const {ActiveIngredient.aha},
      ),
    SkinCareProduct(
      id: 6,
      name: 'Barrier Moisturizer',
      type: ProductType.moisturizer,
      useTime: UseTime.both,
    ),
    SkinCareProduct(
      id: 7,
      name: 'Daily Sunscreen',
      type: ProductType.sunscreen,
      useTime: UseTime.am,
    ),
  ];
}

void main() {
  group('IrritationMode model & JSON codec', () {
    test('severity defaults suggest 3, 7, 14 days and duration math is inclusive',
        () {
      expect(IrritationSeverity.mild.suggestedDays, 3);
      expect(IrritationSeverity.moderate.suggestedDays, 7);
      expect(IrritationSeverity.strong.suggestedDays, 14);

      final start = DateTime(2026, 12, 3, 18, 30);
      final mode = IrritationMode.start(
        today: start,
        severity: IrritationSeverity.moderate,
        days: 7,
      );

      expect(mode.startDate, DateTime(2026, 12, 3));
      expect(mode.endDate, DateTime(2026, 12, 9));
      expect(mode.durationDays, 7);
      expect(mode.gentleRestart, isTrue);
      expect(mode.endedEarly, isFalse);
      expect(mode.restartStartDate, DateTime(2026, 12, 10));
      expect(mode.restartEndDate, DateTime(2026, 12, 16));
      expect(mode.dayNumberOn(DateTime(2026, 12, 2)), isNull);
      expect(mode.dayNumberOn(DateTime(2026, 12, 3)), 1);
      expect(mode.dayNumberOn(DateTime(2026, 12, 9)), 7);
      expect(mode.dayNumberOn(DateTime(2026, 12, 10)), isNull);
      expect(mode.phaseOn(DateTime(2026, 12, 9)), IrritationPhase.active);
      expect(mode.phaseOn(DateTime(2026, 12, 10)), IrritationPhase.gentleRestart);
      expect(mode.phaseOn(DateTime(2026, 12, 16)), IrritationPhase.gentleRestart);
      expect(mode.phaseOn(DateTime(2026, 12, 17)), IrritationPhase.inactive);
      expect(mode.isExpiredOn(DateTime(2026, 12, 16)), isFalse);
      expect(mode.isExpiredOn(DateTime(2026, 12, 17)), isTrue);
    });

    test('round-trips JSON and rejects invalid shapes or lengths', () {
      final original = IrritationMode(
        startDate: DateTime(2026, 12, 3),
        endDate: DateTime(2026, 12, 16),
        severity: IrritationSeverity.strong,
        gentleRestart: false,
        endedEarly: false,
      );
      final parsed = IrritationMode.tryFromJson(original.toJson());
      expect(parsed, equals(original));

      final badInputs = <dynamic>[
        null,
        '2026-12-03',
        <String, dynamic>{},
        {
          'startDate': '2026-02-30',
          'endDate': '2026-03-05',
          'severity': 'mild',
          'gentleRestart': true,
        },
        {
          // endDate before startDate
          'startDate': '2026-12-10',
          'endDate': '2026-12-09',
          'severity': 'mild',
          'gentleRestart': true,
        },
        {
          // 31 days (> max 30)
          'startDate': '2026-12-01',
          'endDate': '2026-12-31',
          'severity': 'strong',
          'gentleRestart': true,
        },
        {
          'startDate': '2026-12-01',
          'endDate': '2026-12-07',
          'severity': 'extreme',
          'gentleRestart': true,
        },
        {
          'startDate': '2026-12-01',
          'endDate': '2026-12-07',
          'severity': 'mild',
          'gentleRestart': 'yes',
        },
        {
          'startDate': '2026-12-01',
          'endDate': '2026-12-07',
          'severity': 'mild',
          'gentleRestart': true,
          'extra': 1,
        },
      ];
      for (final bad in badInputs) {
        expect(IrritationMode.tryFromJson(bad), isNull, reason: 'Bad: $bad');
      }

      // Boundary 30 days is valid.
      expect(
        IrritationMode.tryFromJson({
          'startDate': '2026-12-01',
          'endDate': '2026-12-30',
          'severity': 'strong',
          'gentleRestart': true,
        }),
        isNotNull,
      );
    });
  });

  group('IrritationModeResolver active filtering & gentle restart', () {
    test(
        'while active: removes retinol, AHA, and strong-active masks, preserves layering order, keeps sunscreen in AM, labels Recovery night',
        () {
      final monday = DateTime(2026, 12, 7); // Retinol night
      final tuesday = DateTime(2026, 12, 8); // AHA night
      final wednesday = DateTime(2026, 12, 9); // Mask night (Centella Mask)
      final shelf = _fullShelf(includeStrongMask: true);
      final plan = RoutineEngine.generate(
        shelf,
        today: monday,
        config: const RoutineConfig(
          retinolNightsPerWeek: 2,
          ahaNightsPerWeek: 2,
          maskNightsPerWeek: 1,
        ),
      );

      final mode = IrritationMode.start(
        today: monday,
        severity: IrritationSeverity.mild,
        days: 3,
      );

      for (final day in [monday, tuesday, wednesday]) {
        final effective = IrritationModeResolver.applyToDay(
          planned: plan.forDate(day),
          plan: plan,
          date: day,
          mode: mode,
        );
        expect(effective.pmLabel, 'Recovery night');
        // Sunscreen stays in AM; strong actives absent in both AM and PM.
        expect(
          effective.am.map((s) => s.product.type),
          contains(ProductType.sunscreen),
        );
        expect(
          effective.pm.any(IrritationModeResolver.isStrongActiveStep),
          isFalse,
        );
        expect(
          effective.pm.map((s) => s.product.name),
          isNot(contains('AHA Peel Mask')),
        );
        // Gentle steps stay in exact layering order (Cleanser -> [Mask] -> Serum -> Moisturizer).
        final types = effective.pm.map((s) => s.type).toList();
        expect(types.first, ProductType.cleanser);
        expect(types.last, ProductType.moisturizer);
      }

      // Non-strong Centella mask stays on Mask night (Wed) during Recovery night.
      final wednesdayEffective = IrritationModeResolver.applyToDay(
        planned: plan.forDate(wednesday),
        plan: plan,
        date: wednesday,
        mode: mode,
      );
      expect(
        wednesdayEffective.pm.map((s) => s.product.name),
        ['Gentle Cleanser', 'Centella Mask', 'Niacinamide Serum', 'Barrier Moisturizer'],
      );
    });

    test('no strong actives on shelf: mode is harmless', () {
      final date = DateTime(2026, 12, 3);
      final gentleShelf = [
        SkinCareProduct(
          id: 1,
          name: 'Gentle Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
        ),
        SkinCareProduct(
          id: 2,
          name: 'Barrier Moisturizer',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
        ),
      ];
      expect(
        IrritationModeResolver.hasStrongActiveProducts(gentleShelf, date: date),
        isFalse,
      );
      final plan = RoutineEngine.generate(gentleShelf, today: date);
      final mode = IrritationMode.start(
        today: date,
        severity: IrritationSeverity.mild,
        days: 3,
      );
      final effective = IrritationModeResolver.applyToDay(
        planned: plan.forDate(date),
        plan: plan,
        date: date,
        mode: mode,
      );
      expect(effective.pmLabel, 'Recovery night');
      expect(
        effective.pm.map((s) => s.product.name),
        ['Gentle Cleanser', 'Barrier Moisturizer'],
      );
    });

    test(
        'gentle restart caps retinol and AHA nights to 1 each across 7 days, keeping first occurrence of each and turning extras into Rest night',
        () {
      // Config: 3 Retinol, 2 AHA (Mon=Ret, Tue=AHA, Wed=Ret, Fri=AHA, Sat=Ret)
      final start = DateTime(2026, 12, 3); // Thu
      final shelf = _fullShelf();
      final plan = RoutineEngine.generate(
        shelf,
        today: start,
        config: const RoutineConfig(
          retinolNightsPerWeek: 3,
          ahaNightsPerWeek: 2,
          maskNightsPerWeek: 1,
        ),
      );
      final mode = IrritationMode.start(
        today: start,
        severity: IrritationSeverity.moderate,
        days: 7, // Dec 3 .. Dec 9; restart = Dec 10 (Thu) .. Dec 16 (Wed)
        gentleRestart: true,
      );

      final window = IrritationModeResolver.analyzeRestartWindow(
        plan: plan,
        mode: mode,
      );
      expect(window.length, 7);

      // Chronological restart week (Thu Dec 10 .. Wed Dec 16):
      // Thu Dec 10: Mask (first rest day -> Mask night, no cap)
      // Fri Dec 11: AHA #1 -> KEPT
      // Sat Dec 12: Retinol #1 -> KEPT
      // Sun Dec 13: Rest (no cap)
      // Mon Dec 14: Retinol #2 -> CAPPED to Rest night
      // Tue Dec 15: AHA #2 -> CAPPED to Rest night
      // Wed Dec 16: Retinol #3 -> CAPPED to Rest night
      expect(window.map((w) => w.effectiveLabel).toList(), [
        'Mask night',
        'AHA night',
        'Retinol night',
        'Rest night',
        'Rest night',
        'Rest night',
        'Rest night',
      ]);
      expect(window.where((w) => w.isCapped).map((w) => w.date.day).toList(), [
        14,
        15,
        16,
      ]);

      final dec14Effective = IrritationModeResolver.applyToDay(
        planned: plan.forDate(DateTime(2026, 12, 14)),
        plan: plan,
        date: DateTime(2026, 12, 14),
        mode: mode,
      );
      expect(dec14Effective.pmLabel, 'Rest night');
      expect(
        dec14Effective.pm.any(IrritationModeResolver.isStrongActiveStep),
        isFalse,
      );

      // Day after restart ends (Dec 17) returns to normal planned routine.
      final dec17Effective = IrritationModeResolver.applyToDay(
        planned: plan.forDate(DateTime(2026, 12, 17)),
        plan: plan,
        date: DateTime(2026, 12, 17),
        mode: mode,
      );
      expect(dec17Effective, equals(plan.forDate(DateTime(2026, 12, 17))));
    });

    test('gentleRestart=false or endedEarly skips restart cap', () {
      final start = DateTime(2026, 12, 3);
      final shelf = _fullShelf();
      final plan = RoutineEngine.generate(
        shelf,
        today: start,
        config: const RoutineConfig(
          retinolNightsPerWeek: 3,
          ahaNightsPerWeek: 2,
          maskNightsPerWeek: 0,
        ),
      );
      final noRestart = IrritationMode.start(
        today: start,
        severity: IrritationSeverity.mild,
        days: 3,
        gentleRestart: false,
      );
      final dec7 = DateTime(2026, 12, 7); // Mon (Retinol night)
      expect(
        IrritationModeResolver.applyToDay(
          planned: plan.forDate(dec7),
          plan: plan,
          date: dec7,
          mode: noRestart,
        ).pmLabel,
        'Retinol night',
      );

      final ended = IrritationMode.start(
        today: start,
        severity: IrritationSeverity.moderate,
        days: 7,
        gentleRestart: true,
      ).copyWith(endedEarly: true);
      expect(ended.phaseOn(start), IrritationPhase.inactive);
      expect(ended.phaseOn(DateTime(2026, 12, 14)), IrritationPhase.inactive);
      expect(
        IrritationModeResolver.analyzeRestartWindow(plan: plan, mode: ended),
        isEmpty,
      );
    });
  });

  group('Interaction with AMPM-004 single-day overrides & streak', () {
    test(
        'availableNightSwaps omits strong actives when allowStrongActives=false and existing strong swap is suppressed',
        () {
      final date = DateTime(2026, 12, 7); // Mon (Retinol night)
      final shelf = _fullShelf();
      final plan = RoutineEngine.generate(shelf, today: date);
      final mode = IrritationMode.start(
        today: date,
        severity: IrritationSeverity.mild,
        days: 3,
      );

      expect(
        DayOverrideResolver.availableNightSwaps(
          products: shelf,
          date: date,
          allowStrongActives: false,
        ),
        [NightSwapType.rest, NightSwapType.mask],
      );

      // Even if a strong swap existed in memory, resolveEffectiveDay suppresses it.
      final effectiveWithStaleSwap = IrritationModeResolver.resolveEffectiveDay(
        plan: plan,
        products: shelf,
        date: date,
        mode: mode,
        dayOverride: const DaySlotOverrides(night: SlotOverride.swapRetinol),
      );
      expect(effectiveWithStaleSwap.pmLabel, 'Recovery night');
      expect(
        effectiveWithStaleSwap.pm.any(IrritationModeResolver.isStrongActiveStep),
        isFalse,
      );

      // skip_slot still applies after mode filter and remains streak-neutral.
      final effectiveSkipped = IrritationModeResolver.resolveEffectiveDay(
        plan: plan,
        products: shelf,
        date: date,
        mode: mode,
        dayOverride: const DaySlotOverrides(
          morning: SlotOverride.skipSlot,
          night: SlotOverride.skipSlot,
        ),
      );
      expect(effectiveSkipped.am, isEmpty);
      expect(effectiveSkipped.pm, isEmpty);
      expect(effectiveSkipped.pmLabel, 'Skipped');

      // Completion on Recovery night uses recovery step count (normal rule).
      final recoveryDone = DailyLogRecord.computeDone(
        amPlanIds: effectiveWithStaleSwap.am.map((s) => s.product.id).toSet(),
        pmPlanIds: effectiveWithStaleSwap.pm.map((s) => s.product.id).toSet(),
        amCheckedIds: effectiveWithStaleSwap.am.map((s) => s.product.id).toSet(),
        pmCheckedIds: effectiveWithStaleSwap.pm.map((s) => s.product.id).toSet(),
      );
      expect(recoveryDone, isTrue);
    });
  });

  group('IrritationModeNotifier & DayOverridesNotifier handoff', () {
    test('start, endEarly, auto-expire on load, and dropStrongNightSwapForDate',
        () async {
      final today = DateTime(2026, 12, 3);
      final store = _InMemoryStore();
      final session = SessionManager(store: store);

      final overrideNotifier = DayOverridesNotifier(
        session,
        now: () => today,
      );
      await overrideNotifier.setSlotOverride(
        date: today,
        slot: WidgetSlot.night,
        override: SlotOverride.swapRetinol,
      );
      expect(
        overrideNotifier.state[StreakCalculator.dateKey(today)]?.night,
        SlotOverride.swapRetinol,
      );

      final modeNotifier = IrritationModeNotifier(session, now: () => today);
      expect(
        await modeNotifier.start(
          severity: IrritationSeverity.moderate,
          days: 7,
          gentleRestart: true,
          now: today,
        ),
        isTrue,
      );
      await overrideNotifier.dropStrongNightSwapForDate(today);
      expect(overrideNotifier.state[StreakCalculator.dateKey(today)], isNull);
      expect(modeNotifier.state?.durationDays, 7);

      // End early persists endedEarly=true and marks phase inactive.
      expect(await modeNotifier.endEarly(), isTrue);
      expect(modeNotifier.state?.endedEarly, isTrue);
      expect(modeNotifier.state?.phaseOn(today), IrritationPhase.inactive);

      // Expired stored mode clears automatically on startup load.
      final expiredStore = _InMemoryStore({
        irritationModeStorageKey: jsonEncode(
          IrritationMode(
            startDate: DateTime(2026, 11, 1),
            endDate: DateTime(2026, 11, 5),
            severity: IrritationSeverity.mild,
            gentleRestart: false,
          ).toJson(),
        ),
      });
      final expiredNotifier = IrritationModeNotifier(
        SessionManager(store: expiredStore),
        now: () => today,
      );
      await Future<void>.delayed(Duration.zero);
      expect(expiredNotifier.state, isNull);
      expect(expiredStore.data.containsKey(irritationModeStorageKey), isFalse);
    });
  });
}
