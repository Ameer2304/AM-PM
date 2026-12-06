import 'package:am_pm/features/daily_log/domain/daily_log_record.dart';
import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/routine/domain/day_override.dart';
import 'package:am_pm/features/routine/domain/irritation_mode.dart';
import 'package:am_pm/features/routine/domain/routine_date_preview.dart';
import 'package:am_pm/features/routine/domain/routine_engine.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/routine/domain/weekly_plan_formatter.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';
import 'package:flutter_test/flutter_test.dart';

List<SkinCareProduct> _fullShelf({bool includeMoisturizer = true}) {
  return [
    SkinCareProduct(
      id: 1,
      name: 'Gentle Cleanser',
      type: ProductType.cleanser,
      useTime: UseTime.both,
    ),
    SkinCareProduct(
      id: 2,
      name: 'Clay Mask',
      type: ProductType.mask,
      useTime: UseTime.pm,
    ),
    SkinCareProduct(
      id: 3,
      name: 'Hydrating Toner',
      type: ProductType.toner,
      useTime: UseTime.both,
    ),
    SkinCareProduct(
      id: 4,
      name: 'Niacinamide Serum',
      type: ProductType.serum,
      useTime: UseTime.both,
      actives: {ActiveIngredient.niacinamide},
    ),
    SkinCareProduct(
      id: 5,
      name: 'Retinol Treatment',
      type: ProductType.treatment,
      useTime: UseTime.pm,
      actives: {ActiveIngredient.retinol},
    ),
    SkinCareProduct(
      id: 6,
      name: 'AHA Exfoliant',
      type: ProductType.toner,
      useTime: UseTime.pm,
      actives: {ActiveIngredient.aha},
    ),
    if (includeMoisturizer)
      SkinCareProduct(
        id: 7,
        name: 'Barrier Moisturizer',
        type: ProductType.moisturizer,
        useTime: UseTime.both,
      ),
    SkinCareProduct(
      id: 8,
      name: 'Daily Sunscreen',
      type: ProductType.sunscreen,
      useTime: UseTime.am,
    ),
  ];
}

void main() {
  // 2026-12-07 is a Monday (Retinol night under defaults: Mon Retinol, Tue Mask,
  // Wed AHA, Thu Rest, Fri Retinol, Sat Rest, Sun Rest).
  final monday = DateTime(2026, 12, 7);
  final wednesday = DateTime(2026, 12, 9);
  final thursday = DateTime(2026, 12, 10);

  const bufferedConfig = RoutineConfig(bufferRetinol: true);
  const unbufferedConfig = RoutineConfig(bufferRetinol: false);

  group('applyRetinolBuffer & RoutinePlanner', () {
    test('retinol night moves moisturizer right before retinol and labels it buffer',
        () {
      final shelf = _fullShelf();
      final plan = RoutinePlanner.generate(
        shelf,
        today: monday,
        config: bufferedConfig,
      );

      final mon = plan.days[DateTime.monday]!;
      expect(mon.pmLabel, 'Retinol night');
      expect(
        mon.pm.map((s) => s.product.name).toList(),
        equals([
          'Gentle Cleanser',
          'Hydrating Toner',
          'Niacinamide Serum',
          'Barrier Moisturizer',
          'Retinol Treatment',
        ]),
      );
      // Only one moisturizer step (never duplicated) with detailLabel carrying "buffer".
      final moisturizers =
          mon.pm.where((s) => s.type == ProductType.moisturizer).toList();
      expect(moisturizers, hasLength(1));
      expect(moisturizers.single.note, retinolBufferStepNote);
      expect(moisturizers.single.detailLabel, 'Moisturizer (buffer)');

      // Non-moisturizer steps carry no buffer note.
      expect(
        mon.pm.where((s) => s.type != ProductType.moisturizer).every((s) => s.note == null),
        isTrue,
      );
    });

    test('retinol night without moisturizer stays unchanged and preserves warning',
        () {
      final shelf = _fullShelf(includeMoisturizer: false);
      final raw = RoutineEngine.generate(
        shelf,
        today: monday,
        config: bufferedConfig,
      );
      final buffered = RoutinePlanner.generate(
        shelf,
        today: monday,
        config: bufferedConfig,
      );

      expect(buffered, equals(raw));
      expect(
        buffered.warnings.any(
          (w) => w.code == RoutineWarningCode.missingMoisturizer,
        ),
        isTrue,
      );
    });

    test('AHA night, rest night, mask night, and Morning are unchanged', () {
      final shelf = _fullShelf();
      final raw = RoutineEngine.generate(
        shelf,
        today: monday,
        config: unbufferedConfig,
      );
      final buffered = RoutinePlanner.generate(
        shelf,
        today: monday,
        config: bufferedConfig,
      );

      // Morning is identical every single weekday.
      for (var day = 1; day <= 7; day++) {
        expect(buffered.days[day]!.am, equals(raw.days[day]!.am));
      }

      // Tue = Mask night, Wed = AHA night, Thu/Sat/Sun = Rest night: identical.
      expect(buffered.days[DateTime.tuesday]!.pmLabel, 'Mask night');
      expect(
        buffered.days[DateTime.tuesday],
        equals(raw.days[DateTime.tuesday]),
      );

      expect(buffered.days[DateTime.wednesday]!.pmLabel, 'AHA night');
      expect(
        buffered.days[DateTime.wednesday],
        equals(raw.days[DateTime.wednesday]),
      );

      expect(buffered.days[DateTime.thursday]!.pmLabel, 'Rest night');
      expect(
        buffered.days[DateTime.thursday],
        equals(raw.days[DateTime.thursday]),
      );
    });

    test('shelf with two moisturizers preserves id order and does not duplicate steps',
        () {
      final shelf = [
        ..._fullShelf(),
        SkinCareProduct(
          id: 9,
          name: 'Rich Night Cream',
          type: ProductType.moisturizer,
          useTime: UseTime.pm,
        ),
      ];
      final plan = RoutinePlanner.generate(
        shelf,
        today: monday,
        config: bufferedConfig,
      );
      final monPm = plan.days[DateTime.monday]!.pm;
      expect(
        monPm.map((s) => s.product.name).toList(),
        equals([
          'Gentle Cleanser',
          'Hydrating Toner',
          'Niacinamide Serum',
          'Barrier Moisturizer', // id 7
          'Rich Night Cream', // id 9
          'Retinol Treatment',
        ]),
      );
      expect(monPm[3].detailLabel, 'Moisturizer (buffer)');
      expect(monPm[4].detailLabel, 'Moisturizer (buffer)');
    });

    test('buffering off equals RoutineEngine output byte-for-byte across all consumers',
        () {
      final shelf = _fullShelf();
      final enginePlan = RoutineEngine.generate(
        shelf,
        today: monday,
        config: unbufferedConfig,
      );
      final plannerPlan = RoutinePlanner.generate(
        shelf,
        today: monday,
        config: unbufferedConfig,
      );

      expect(plannerPlan, equals(enginePlan));
      expect(formatWeeklyPlan(plannerPlan), equals(formatWeeklyPlan(enginePlan)));
      for (var day = 1; day <= 7; day++) {
        expect(
          ReminderMessageBuilder.build(
            dayRoutine: plannerPlan.days[day]!,
            isMorning: false,
          ),
          equals(
            ReminderMessageBuilder.build(
              dayRoutine: enginePlan.days[day]!,
              isMorning: false,
            ),
          ),
        );
      }
      final widgetOld = WidgetSummaryBuilder.buildDaySnapshot(
        plan: enginePlan,
        logs: const <String, DailyLogRecord>{},
        pausedDates: const {},
        themeMode: 'light',
        now: DateTime(2026, 12, 7, 20, 0),
      ).toJsonString();
      final widgetNew = WidgetSummaryBuilder.buildDaySnapshot(
        plan: plannerPlan,
        logs: const <String, DailyLogRecord>{},
        pausedDates: const {},
        themeMode: 'light',
        now: DateTime(2026, 12, 7, 20, 0),
      ).toJsonString();
      expect(widgetNew, equals(widgetOld));
    });

    test('Irritation Mode removes retinol first so no buffer applies when active or capped',
        () {
      final shelf = _fullShelf();
      final plan = RoutinePlanner.generate(
        shelf,
        today: monday,
        config: bufferedConfig,
      );
      // Active Mon-Wed (Dec 7..9); 7-day gentle restart Dec 10..16 keeps Fri Dec 11
      // (1st retinol) and caps Mon Dec 14 (2nd retinol).
      final mode = IrritationMode(
        startDate: monday,
        endDate: wednesday,
        severity: IrritationSeverity.mild,
        gentleRestart: true,
      );

      // Active recovery on Monday (planned Retinol night): retinol removed, no buffer.
      final activeMon = IrritationModeResolver.resolveEffectiveDay(
        plan: plan,
        products: shelf,
        date: monday,
        mode: mode,
        dayOverride: null,
        config: bufferedConfig,
      );
      expect(activeMon.pmLabel, IrritationModeResolver.recoveryNightLabel);
      expect(
        activeMon.pm.map((s) => s.product.name).toList(),
        equals([
          'Gentle Cleanser',
          'Hydrating Toner',
          'Niacinamide Serum',
          'Barrier Moisturizer',
        ]),
      );
      expect(activeMon.pm.every((s) => s.note == null), isTrue);

      // Gentle restart 1st retinol night (Fri Dec 11): retinol kept -> buffered.
      final firstRestartRetinol = IrritationModeResolver.resolveEffectiveDay(
        plan: plan,
        products: shelf,
        date: DateTime(2026, 12, 11),
        mode: mode,
        dayOverride: null,
        config: bufferedConfig,
      );
      expect(firstRestartRetinol.pmLabel, 'Retinol night');
      expect(
        firstRestartRetinol.pm.map((s) => s.product.name).toList(),
        equals([
          'Gentle Cleanser',
          'Hydrating Toner',
          'Niacinamide Serum',
          'Barrier Moisturizer',
          'Retinol Treatment',
        ]),
      );
      expect(firstRestartRetinol.pm[3].note, retinolBufferStepNote);

      // Gentle restart capped 2nd retinol night (Mon Dec 14): retinol removed -> no buffer.
      final cappedRetinol = IrritationModeResolver.resolveEffectiveDay(
        plan: plan,
        products: shelf,
        date: DateTime(2026, 12, 14),
        mode: mode,
        dayOverride: null,
        config: bufferedConfig,
      );
      expect(cappedRetinol.pmLabel, 'Rest night');
      expect(
        cappedRetinol.pm.map((s) => s.product.name).toList(),
        equals([
          'Gentle Cleanser',
          'Hydrating Toner',
          'Niacinamide Serum',
          'Barrier Moisturizer',
        ]),
      );
      expect(cappedRetinol.pm.every((s) => s.note == null), isTrue);
    });

    test('DayOverrideResolver swap to retinol buffers when on, and skip_active strips buffer',
        () {
      final shelf = _fullShelf();
      final plan = RoutinePlanner.generate(
        shelf,
        today: thursday,
        config: bufferedConfig,
      );

      // Swap Thursday (Rest night) -> Retinol night with buffering ON.
      final swappedOn = DayOverrideResolver.apply(
        planned: plan.forDate(thursday),
        products: shelf,
        date: thursday,
        override: const DaySlotOverrides(night: SlotOverride.swapRetinol),
        config: bufferedConfig,
      );
      expect(swappedOn.pmLabel, 'Retinol night');
      expect(
        swappedOn.pm.map((s) => s.product.name).toList(),
        equals([
          'Gentle Cleanser',
          'Hydrating Toner',
          'Niacinamide Serum',
          'Barrier Moisturizer',
          'Retinol Treatment',
        ]),
      );
      expect(swappedOn.pm[3].note, retinolBufferStepNote);

      // Same swap with buffering OFF keeps moisturizer after retinol.
      final swappedOff = DayOverrideResolver.apply(
        planned: plan.forDate(thursday),
        products: shelf,
        date: thursday,
        override: const DaySlotOverrides(night: SlotOverride.swapRetinol),
        config: unbufferedConfig,
      );
      expect(
        swappedOff.pm.map((s) => s.product.name).toList(),
        equals([
          'Gentle Cleanser',
          'Hydrating Toner',
          'Niacinamide Serum',
          'Retinol Treatment',
          'Barrier Moisturizer',
        ]),
      );
      expect(swappedOff.pm.every((s) => s.note == null), isTrue);

      // Skip active on Monday (buffered Retinol night) removes buffer note.
      final skippedActive = DayOverrideResolver.apply(
        planned: plan.forDate(monday),
        products: shelf,
        date: monday,
        override: const DaySlotOverrides(night: SlotOverride.skipActive),
        config: bufferedConfig,
      );
      expect(skippedActive.pmLabel, 'Rest night');
      expect(skippedActive.pm.every((s) => s.note == null), isTrue);
      expect(skippedActive.pm.last.product.name, 'Barrier Moisturizer');
    });

    test('date preview, widget summary, reminder message, and weekly share show the same buffered order',
        () {
      final shelf = [
        SkinCareProduct(
          id: 1,
          name: 'Gentle Cleanser',
          type: ProductType.cleanser,
          useTime: UseTime.both,
        ),
        SkinCareProduct(
          id: 2,
          name: 'Retinol Treatment',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: {ActiveIngredient.retinol},
        ),
        SkinCareProduct(
          id: 3,
          name: 'Barrier Moisturizer',
          type: ProductType.moisturizer,
          useTime: UseTime.both,
        ),
      ];
      final plan = RoutinePlanner.generate(
        shelf,
        today: monday,
        config: bufferedConfig,
      );
      const expectedOrder = [
        'Gentle Cleanser',
        'Barrier Moisturizer',
        'Retinol Treatment',
      ];

      // 1. Plan output (Routine / Today).
      expect(
        plan.days[DateTime.monday]!.pm.map((s) => s.product.name).toList(),
        equals(expectedOrder),
      );

      // 2. Date preview (next Monday, 7 days out).
      final preview = previewRoutineFor(
        DateTime(2026, 12, 14),
        shelf,
        bufferedConfig,
        null,
        today: monday,
      );
      expect(
        preview.dayRoutine.pm.map((s) => s.product.name).toList(),
        equals(expectedOrder),
      );
      expect(preview.dayRoutine.pm[1].detailLabel, 'Moisturizer (buffer)');

      // 3. Widget summary (first 3 steps of PM).
      final widgetSnap = WidgetSummaryBuilder.buildDaySnapshot(
        plan: plan,
        logs: const <String, DailyLogRecord>{},
        pausedDates: const {},
        themeMode: 'light',
        now: DateTime(2026, 12, 7, 20, 0),
        effectiveDayRoutine: plan.forDate(monday),
      );
      expect(widgetSnap.pm.stepNames, equals(expectedOrder));

      // 4. Reminder message builder.
      final reminder = ReminderMessageBuilder.build(
        dayRoutine: plan.forDate(monday),
        isMorning: false,
      )!;
      expect(reminder.title, 'Night routine: Retinol night');
      expect(
        reminder.body,
        'Gentle Cleanser > Barrier Moisturizer > Retinol Treatment',
      );

      // 5. Weekly share text.
      final shared = formatWeeklyPlan(plan);
      expect(
        shared,
        contains(
          'Monday Night (Retinol night): Gentle Cleanser > Barrier Moisturizer > Retinol Treatment',
        ),
      );
    });
  });
}
