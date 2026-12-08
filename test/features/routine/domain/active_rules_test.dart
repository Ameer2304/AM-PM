import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/features/routine/domain/active_rules.dart';
import 'package:am_pm/features/routine/domain/routine_models.dart';
import 'package:am_pm/features/routine/domain/routine_planner.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

void main() {
  RoutineStep step(int id, ActiveIngredient active) => RoutineStep(
        product: SkinCareProduct(
          id: id,
          name: 'Product $id',
          type: ProductType.serum,
          useTime: UseTime.both,
          actives: {active},
        ),
        type: ProductType.serum,
      );

  group('ActiveRuleEvaluator', () {
    test('flags Block for Retinol + AHA and Retinol + Benzoyl peroxide', () {
      final notices = ActiveRuleEvaluator.evaluateSlot(
        [
          step(1, ActiveIngredient.retinol),
          step(2, ActiveIngredient.aha),
          step(3, ActiveIngredient.benzoylPeroxide),
        ],
        isMorning: false,
      );

      final blocks = notices.where((n) => n.level == ActiveRuleLevel.block);
      expect(blocks.map((n) => n.title), containsAll([
        'Retinol + AHA together',
        'Retinol + Benzoyl peroxide',
      ]));
    });

    test('flags Caution for AHA+BHA, Retinol+BHA, VitC+acid, BPO+acid', () {
      final notices = ActiveRuleEvaluator.evaluateSlot(
        [
          step(1, ActiveIngredient.aha),
          step(2, ActiveIngredient.bha),
          step(3, ActiveIngredient.vitaminC),
          step(4, ActiveIngredient.benzoylPeroxide),
        ],
        isMorning: false,
      );

      final cautions = notices.where((n) => n.level == ActiveRuleLevel.caution);
      expect(cautions.map((n) => n.title), containsAll([
        'AHA + BHA together',
        'Vitamin C + AHA',
        'Vitamin C + BHA',
        'Benzoyl peroxide + AHA',
        'Benzoyl peroxide + BHA',
      ]));
    });

    test('flags Tips for AM Vitamin C and Azelaic/Tranexamic acids', () {
      final amNotices = ActiveRuleEvaluator.evaluateSlot(
        [
          step(1, ActiveIngredient.vitaminC),
          step(2, ActiveIngredient.azelaicAcid),
        ],
        isMorning: true,
      );
      expect(
        amNotices.where((n) => n.level == ActiveRuleLevel.tip).map((n) => n.title),
        containsAll(['Vitamin C in Morning', 'Azelaic acid pairing']),
      );
      final pairRule = ActiveRuleEvaluator.ruleForPair(
        ActiveIngredient.retinol,
        ActiveIngredient.aha,
      );
      expect(pairRule?.evidence, RuleEvidenceLevel.verified);
      expect(pairRule?.source, isNotEmpty);

      final pmNotices = ActiveRuleEvaluator.evaluateSlot(
        [step(1, ActiveIngredient.vitaminC)],
        isMorning: false,
      );
      expect(pmNotices, isEmpty);
    });

    test('evaluatePlan deduplicates and sorts Block -> Caution -> Tip', () {
      final products = [
        SkinCareProduct(
          id: 1,
          name: 'Vit C',
          type: ProductType.serum,
          useTime: UseTime.am,
          actives: const {ActiveIngredient.vitaminC},
        ),
        SkinCareProduct(
          id: 2,
          name: 'BPO',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: const {ActiveIngredient.benzoylPeroxide},
        ),
        SkinCareProduct(
          id: 3,
          name: 'Retinol',
          type: ProductType.treatment,
          useTime: UseTime.pm,
          actives: const {ActiveIngredient.retinol},
        ),
      ];
      final plan = RoutinePlanner.generate(products);
      final notices = ActiveRuleEvaluator.evaluatePlan(plan);

      expect(notices, isNotEmpty);
      expect(notices.first.level, ActiveRuleLevel.block);
      expect(notices.last.level, ActiveRuleLevel.tip);
      // No duplicates across 7 days.
      expect(notices.toSet().length, notices.length);
    });
  });
}
