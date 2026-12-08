import 'package:flutter_test/flutter_test.dart';
import 'package:am_pm/features/track_product/domain/ingredient_dictionary.dart';
import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

void main() {
  group('IngredientDictionary (AMPM-060 / AMPM-038)', () {
    test('matches exact INCI, aliases, partial names, and flags unknowns', () {
      final exact = IngredientDictionary.lookup('Niacinamide');
      expect(exact.confidence, IngredientMatchConfidence.exact);
      expect(exact.entry?.active, ActiveIngredient.niacinamide);

      final alias = IngredientDictionary.lookup('Vitamin C');
      expect(alias.confidence, IngredientMatchConfidence.alias);
      expect(alias.entry?.active, ActiveIngredient.vitaminC);

      final partial = IngredientDictionary.lookup('2% Salicylic Acid (BHA)');
      expect(partial.confidence, IngredientMatchConfidence.partial);
      expect(partial.entry?.active, ActiveIngredient.bha);

      final unknown = IngredientDictionary.lookup('Aqua');
      expect(unknown.confidence, IngredientMatchConfidence.unknown);
      expect(unknown.isUnknown, isTrue);
      expect(unknown.entry, isNull);
    });

    test('parses comma/newline lists into detectedActives and unknownTokens', () {
      const raw = '''
Aqua, Glycerin, Niacinamide,
Lactic Acid, Potassium Azeloyl Diglycinate, Phenoxyethanol
''';
      final result = IngredientDictionary.parseIngredientList(raw);

      expect(result.detectedActives, {
        ActiveIngredient.niacinamide,
        ActiveIngredient.aha,
        ActiveIngredient.azelaicAcid,
      });
      expect(result.unknownTokens, ['Aqua', 'Glycerin', 'Phenoxyethanol']);
      expect(result.matches.length, 6);
    });
  });
}
