import 'package:am_pm/features/reminders/domain/reminder_message_builder.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';
import 'package:am_pm/features/widget/domain/widget_summary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SkinCareProduct note JSON and validation', () {
    Map<String, dynamic> baseJson({dynamic note, bool includeNote = false}) => {
          'id': 10,
          'name': 'Retinol Serum',
          'type': 'treatment',
          'useTime': 'pm',
          'actives': ['retinol'],
          if (includeNote) 'note': note,
        };

    test('missing note imports as null and is omitted from toJson', () {
      final product = SkinCareProduct.fromJson(baseJson());
      expect(product.note, isNull);
      expect(product.toJson().containsKey('note'), isFalse);
    });

    test('empty and whitespace-only notes normalize to null', () {
      expect(
        SkinCareProduct.fromJson(baseJson(includeNote: true, note: '')).note,
        isNull,
      );
      expect(
        SkinCareProduct.fromJson(baseJson(includeNote: true, note: '   \t '))
            .note,
        isNull,
      );
      expect(
        SkinCareProduct(id: 1, name: 'Cleanser', note: '   ').note,
        isNull,
      );
    });

    test('trims surrounding whitespace and preserves up to 80 chars', () {
      final trimmed = SkinCareProduct.fromJson(
        baseJson(includeNote: true, note: '  wait 2 min, pea-sized amount  '),
      );
      expect(trimmed.note, 'wait 2 min, pea-sized amount');
      expect(trimmed.toJson()['note'], 'wait 2 min, pea-sized amount');

      final maxNote = 'a' * SkinCareProduct.maxNoteLength;
      final atLimit = SkinCareProduct.fromJson(
        baseJson(includeNote: true, note: maxNote),
      );
      expect(atLimit.note, maxNote);
      expect(atLimit.note!.length, 80);
    });

    test('rejects 81 characters and non-string note values', () {
      final tooLong = 'a' * (SkinCareProduct.maxNoteLength + 1);
      expect(
        () => SkinCareProduct(id: 1, name: 'Retinol', note: tooLong),
        throwsArgumentError,
      );
      expect(
        () => SkinCareProduct.fromJson(
          baseJson(includeNote: true, note: tooLong),
        ),
        throwsArgumentError,
      );
      expect(
        () => SkinCareProduct.fromJson(baseJson(includeNote: true, note: 123)),
        throwsArgumentError,
      );
    });

    test('copyWith updates and clears note', () {
      final p = SkinCareProduct(
        id: 1,
        name: 'Retinol',
        note: 'avoid eye area',
      );
      expect(p.copyWith(note: '  pea-sized  ').note, 'pea-sized');
      expect(p.copyWith(clearNote: true).note, isNull);
    });
  });

  group('Product notes do not alter plan order, counts, widget, or reminders',
      () {
    final plainShelf = [
      SkinCareProduct(
        id: 1,
        name: 'Gentle Cleanser',
        type: ProductType.cleanser,
        useTime: UseTime.both,
      ),
      SkinCareProduct(
        id: 2,
        name: 'Retinol Serum',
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
      SkinCareProduct(
        id: 4,
        name: 'Daily Sunscreen',
        type: ProductType.sunscreen,
        useTime: UseTime.am,
      ),
    ];

    final notedShelf = [
      plainShelf[0].copyWith(note: 'lukewarm water'),
      plainShelf[1].copyWith(note: 'pea-sized amount, avoid eye area'),
      plainShelf[2].copyWith(note: 'wait 2 min'),
      plainShelf[3].copyWith(note: 'two fingers'),
    ];

    test('order, counts, widget summary, and reminder text stay unchanged', () {
      final monday = DateTime(2026, 12, 7, 20, 0);
      final plainPlan = RoutinePlanner.generate(plainShelf, today: monday);
      final notedPlan = RoutinePlanner.generate(notedShelf, today: monday);

      for (var day = 1; day <= 7; day++) {
        final plainDay = plainPlan.days[day]!;
        final notedDay = notedPlan.days[day]!;
        expect(
          notedDay.am.map((s) => s.product.id).toList(),
          plainDay.am.map((s) => s.product.id).toList(),
        );
        expect(
          notedDay.pm.map((s) => s.product.id).toList(),
          plainDay.pm.map((s) => s.product.id).toList(),
        );
        expect(notedDay.pmLabel, plainDay.pmLabel);
      }

      final plainDay = plainPlan.forDate(monday);
      final notedDay = notedPlan.forDate(monday);

      // Widget summary contains only product names, never step notes.
      final plainWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: plainPlan,
        logs: const {},
        now: monday,
      );
      final notedWidget = WidgetSummaryBuilder.buildSlotSummary(
        plan: notedPlan,
        logs: const {},
        now: monday,
      );
      expect(notedWidget.stepCount, plainWidget.stepCount);
      expect(notedWidget.stepNames, plainWidget.stepNames);
      expect(notedWidget.nightLabel, plainWidget.nightLabel);
      for (final name in notedWidget.stepNames) {
        expect(name, isNot(contains('wait 2 min')));
        expect(name, isNot(contains('pea-sized')));
      }

      // Reminder notification text contains only product names, never step notes.
      final plainAmMsg = ReminderMessageBuilder.build(
        dayRoutine: plainDay,
        isMorning: true,
      )!;
      final notedAmMsg = ReminderMessageBuilder.build(
        dayRoutine: notedDay,
        isMorning: true,
      )!;
      final plainPmMsg = ReminderMessageBuilder.build(
        dayRoutine: plainDay,
        isMorning: false,
      )!;
      final notedPmMsg = ReminderMessageBuilder.build(
        dayRoutine: notedDay,
        isMorning: false,
      )!;
      expect(notedAmMsg.title, plainAmMsg.title);
      expect(notedAmMsg.body, plainAmMsg.body);
      expect(notedPmMsg.title, plainPmMsg.title);
      expect(notedPmMsg.body, plainPmMsg.body);
      expect(notedPmMsg.body, isNot(contains('pea-sized')));
      expect(notedPmMsg.body, isNot(contains('wait 2 min')));
    });
  });
}
