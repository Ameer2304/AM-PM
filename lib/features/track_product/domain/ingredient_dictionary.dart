import 'package:am_pm/features/track_product/domain/models/skincare_product.dart';

/// Match confidence for an offline INCI / common-name lookup (`AMPM-060`).
enum IngredientMatchConfidence {
  exact('Exact'),
  alias('Alias'),
  partial('Partial'),
  unknown('Unknown');

  final String label;
  const IngredientMatchConfidence(this.label);
}

/// Verified offline dictionary entry mapping standard INCI chemical names and
/// common aliases to an [ActiveIngredient].
///
/// Source: Standard INCI (International Nomenclature of Cosmetic Ingredients)
/// factual chemical nomenclature — no third-party proprietary dataset copied.
class IngredientDictionaryEntry {
  final String canonicalInci;
  final ActiveIngredient active;
  final List<String> aliases;
  final String source;

  const IngredientDictionaryEntry({
    required this.canonicalInci,
    required this.active,
    required this.aliases,
    this.source = 'Standard INCI nomenclature',
  });
}

/// Result of matching one ingredient token against [IngredientDictionary].
class IngredientParseMatch {
  final String rawToken;
  final IngredientDictionaryEntry? entry;
  final IngredientMatchConfidence confidence;

  const IngredientParseMatch({
    required this.rawToken,
    required this.entry,
    required this.confidence,
  });

  bool get isUnknown => confidence == IngredientMatchConfidence.unknown;
}

/// Aggregate result of parsing a comma/newline-separated ingredient list.
class IngredientParseResult {
  final List<IngredientParseMatch> matches;
  final Set<ActiveIngredient> detectedActives;
  final List<String> unknownTokens;

  const IngredientParseResult({
    required this.matches,
    required this.detectedActives,
    required this.unknownTokens,
  });
}

/// Bundled offline ingredient dictionary and alias table (`AMPM-060`).
/// Prerequisite for ingredient-list auto-tick (`AMPM-038`), OCR (`AMPM-042`),
/// and wishlist checker (`AMPM-057`).
class IngredientDictionary {
  static const List<IngredientDictionaryEntry> entries = [
    IngredientDictionaryEntry(
      canonicalInci: 'retinol',
      active: ActiveIngredient.retinol,
      aliases: [
        'retinal',
        'retinaldehyde',
        'retinyl palmitate',
        'retinyl propionate',
        'hydroxypinacolone retinoate',
        'adapalene',
        'granactive retinoid',
      ],
    ),
    IngredientDictionaryEntry(
      canonicalInci: 'glycolic acid',
      active: ActiveIngredient.aha,
      aliases: [
        'lactic acid',
        'mandelic acid',
        'malic acid',
        'tartaric acid',
        'citric acid',
        'aha',
        'alpha hydroxy acid',
      ],
    ),
    IngredientDictionaryEntry(
      canonicalInci: 'salicylic acid',
      active: ActiveIngredient.bha,
      aliases: [
        'bha',
        'beta hydroxy acid',
        'betaine salicylate',
        'capryloyl salicylic acid',
        'lha',
      ],
    ),
    IngredientDictionaryEntry(
      canonicalInci: 'niacinamide',
      active: ActiveIngredient.niacinamide,
      aliases: ['nicotinamide', 'vitamin b3'],
    ),
    IngredientDictionaryEntry(
      canonicalInci: 'alpha-arbutin',
      active: ActiveIngredient.alphaArbutin,
      aliases: ['alpha arbutin', 'arbutin'],
    ),
    IngredientDictionaryEntry(
      canonicalInci: 'centella asiatica extract',
      active: ActiveIngredient.centella,
      aliases: [
        'centella asiatica',
        'centella',
        'cica',
        'madecassoside',
        'asiaticoside',
        'madecassic acid',
        'asiatic acid',
      ],
    ),
    IngredientDictionaryEntry(
      canonicalInci: 'azelaic acid',
      active: ActiveIngredient.azelaicAcid,
      aliases: ['potassium azeloyl diglycinate', 'azelaic'],
    ),
    IngredientDictionaryEntry(
      canonicalInci: 'ascorbic acid',
      active: ActiveIngredient.vitaminC,
      aliases: [
        'l-ascorbic acid',
        'vitamin c',
        '3-o-ethyl ascorbic acid',
        'ethyl ascorbic acid',
        'sodium ascorbyl phosphate',
        'magnesium ascorbyl phosphate',
        'ascorbyl glucoside',
        'tetrahexyldecyl ascorbate',
      ],
    ),
    IngredientDictionaryEntry(
      canonicalInci: 'benzoyl peroxide',
      active: ActiveIngredient.benzoylPeroxide,
      aliases: ['bpo'],
    ),
    IngredientDictionaryEntry(
      canonicalInci: 'tranexamic acid',
      active: ActiveIngredient.tranexamicAcid,
      aliases: ['txa', 'cetyl tranexamate mesylate'],
    ),
  ];

  static String _normalize(String raw) => raw
      .toLowerCase()
      .replaceAll(RegExp(r'\([^)]*\)'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Looks up a single ingredient token and returns its match + confidence.
  static IngredientParseMatch lookup(String rawToken) {
    final normalized = _normalize(rawToken);
    if (normalized.isEmpty) {
      return IngredientParseMatch(
        rawToken: rawToken,
        entry: null,
        confidence: IngredientMatchConfidence.unknown,
      );
    }

    for (final entry in entries) {
      if (normalized == entry.canonicalInci) {
        return IngredientParseMatch(
          rawToken: rawToken.trim(),
          entry: entry,
          confidence: IngredientMatchConfidence.exact,
        );
      }
    }

    for (final entry in entries) {
      for (final alias in entry.aliases) {
        if (normalized == alias) {
          return IngredientParseMatch(
            rawToken: rawToken.trim(),
            entry: entry,
            confidence: IngredientMatchConfidence.alias,
          );
        }
      }
    }

    for (final entry in entries) {
      if (normalized.contains(entry.canonicalInci) ||
          entry.aliases.any(
            (a) => a.length >= 4 && normalized.contains(a),
          )) {
        return IngredientParseMatch(
          rawToken: rawToken.trim(),
          entry: entry,
          confidence: IngredientMatchConfidence.partial,
        );
      }
    }

    return IngredientParseMatch(
      rawToken: rawToken.trim(),
      entry: null,
      confidence: IngredientMatchConfidence.unknown,
    );
  }

  /// Parses a raw ingredient list (comma, semicolon, or newline separated) into
  /// matched actives, per-token confidence, and flagged unknown ingredients.
  static IngredientParseResult parseIngredientList(String rawText) {
    final tokens = rawText
        .split(RegExp(r'[,;\n]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final matches = <IngredientParseMatch>[];
    final detected = <ActiveIngredient>{};
    final unknowns = <String>[];

    for (final token in tokens) {
      final match = lookup(token);
      matches.add(match);
      if (match.entry != null) {
        detected.add(match.entry!.active);
      } else {
        unknowns.add(match.rawToken);
      }
    }

    return IngredientParseResult(
      matches: List<IngredientParseMatch>.unmodifiable(matches),
      detectedActives: Set<ActiveIngredient>.unmodifiable(detected),
      unknownTokens: List<String>.unmodifiable(unknowns),
    );
  }
}
