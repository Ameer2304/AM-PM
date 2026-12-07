/// Maximum character length for a user's personal note on an ingredient guide
/// entry (after trimming).
const int maxIngredientNoteLength = 200;

/// One offline reference entry in the Ingredient Guide, reusing the app's
/// verified wording from `docs/ROUTINE_RULES.md`.
class IngredientGuideEntry {
  final String id;
  final String title;
  final String whenUsed;
  final String ruleSummary;
  final List<String> keywords;

  const IngredientGuideEntry({
    required this.id,
    required this.title,
    required this.whenUsed,
    required this.ruleSummary,
    this.keywords = const [],
  });
}

/// Static offline guide entries grounded in `docs/ROUTINE_RULES.md`.
const List<IngredientGuideEntry> kIngredientGuideEntries = [
  IngredientGuideEntry(
    id: 'retinol',
    title: 'Retinol',
    whenUsed: 'PM only · Treatment slot',
    ruleSummary:
        'Scheduled at night only (default 2 nights/week, 0–3 in Settings) and never on the same night as AHA. Placed in the Treatment slot after Serums and before Moisturizer (or after Moisturizer when Retinol buffering is enabled). Paused during Irritation mode and capped to 1 night during gentle restart.',
    keywords: ['retinoid', 'strong active', 'buffer', 'night'],
  ),
  IngredientGuideEntry(
    id: 'aha',
    title: 'AHA',
    whenUsed: 'PM only · Treatment slot',
    ruleSummary:
        'Scheduled at night only (default 1 night/week, 0–3 in Settings) and never on the same night as Retinol. Placed in the Treatment slot regardless of product type (for example, an AHA Toner). If a product lists both Retinol and AHA, AM/PM treats it as Retinol and shows a warning.',
    keywords: ['acid', 'exfoliant', 'glycolic', 'lactic', 'strong active'],
  ),
  IngredientGuideEntry(
    id: 'niacinamide',
    title: 'Niacinamide',
    whenUsed: 'Daily (AM, PM, or Both)',
    ruleSummary:
        'Treated as a gentle daily active. Scheduled every day according to the product\'s chosen use time (AM, PM, or Both) in normal layering order: Cleanser > Toner > Serum > Treatment > Moisturizer > Sunscreen (AM).',
    keywords: ['vitamin b3', 'daily', 'gentle'],
  ),
  IngredientGuideEntry(
    id: 'alphaArbutin',
    title: 'Alpha arbutin',
    whenUsed: 'Daily (AM, PM, or Both)',
    ruleSummary:
        'Treated as a gentle daily active. Scheduled every day according to the product\'s chosen use time (AM, PM, or Both) in normal layering order without conflicting with Retinol or AHA nights.',
    keywords: ['arbutin', 'dark marks', 'daily', 'gentle'],
  ),
  IngredientGuideEntry(
    id: 'centella',
    title: 'Centella',
    whenUsed: 'Daily (AM, PM, or Both)',
    ruleSummary:
        'Treated as a gentle daily active. Scheduled every day according to the product\'s chosen use time (AM, PM, or Both), and kept in your routine during Irritation mode recovery nights.',
    keywords: ['cica', 'soothing', 'recovery', 'gentle'],
  ),
  IngredientGuideEntry(
    id: 'sunscreen',
    title: 'Sunscreen',
    whenUsed: 'AM only · Always last',
    ruleSummary:
        'Always placed at the very end of the Morning (AM) routine and never scheduled in PM, regardless of use time. Kept in AM even during Irritation mode. Missing sunscreen emits a reminder warning on the Routine tab.',
    keywords: ['spf', 'uv', 'morning', 'dark marks'],
  ),
  IngredientGuideEntry(
    id: 'masks',
    title: 'Masks',
    whenUsed: 'PM rest nights · After Cleanser',
    ruleSummary:
        'Non-strong masks are PM-only and scheduled on rest nights (default 1 night/week, up to 7 minus Retinol and AHA nights), placed directly after Cleanser. A mask containing Retinol or AHA is scheduled as a strong active in the Treatment slot instead.',
    keywords: ['sheet mask', 'clay mask', 'rest night'],
  ),
];

/// Valid entry IDs for [kIngredientGuideEntries].
final Set<String> kIngredientGuideIds = {
  for (final entry in kIngredientGuideEntries) entry.id,
};

/// Pure-Dart search and note normalization helpers for the Ingredient Guide.
class IngredientGuideRules {
  const IngredientGuideRules._();

  /// Trims [raw] and returns `null` when empty, or truncates nothing and
  /// returns `null` if over [maxIngredientNoteLength].
  static String? normalizeNote(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.length > maxIngredientNoteLength) {
      throw ArgumentError.value(
        raw,
        'note',
        'Ingredient note must be at most $maxIngredientNoteLength characters.',
      );
    }
    return trimmed;
  }

  /// Filters [kIngredientGuideEntries] case-insensitively across title,
  /// timing, rule summary, keywords, and any saved user note for each entry.
  static List<IngredientGuideEntry> search(
    String query, {
    Map<String, String> userNotes = const {},
  }) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return kIngredientGuideEntries;
    return kIngredientGuideEntries.where((entry) {
      if (entry.title.toLowerCase().contains(trimmed)) return true;
      if (entry.whenUsed.toLowerCase().contains(trimmed)) return true;
      if (entry.ruleSummary.toLowerCase().contains(trimmed)) return true;
      if (entry.keywords.any((k) => k.toLowerCase().contains(trimmed))) {
        return true;
      }
      final note = userNotes[entry.id];
      if (note != null && note.toLowerCase().contains(trimmed)) return true;
      return false;
    }).toList();
  }
}
