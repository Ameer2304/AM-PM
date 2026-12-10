/// Categorized error kinds for online product lookup (`AMPM-019`).
enum ProductLookupErrorKind {
  offline,
  timeout,
  serverError,
  disabled,
}

/// Typed exception carrying a plain-English user-facing error message.
class ProductLookupException implements Exception {
  final ProductLookupErrorKind kind;
  final String userMessage;

  const ProductLookupException(this.kind, this.userMessage);

  @override
  String toString() => 'ProductLookupException($kind: $userMessage)';
}

/// One sanitized online product lookup match (`AMPM-019`).
///
/// Treated as untrusted input from third-party APIs: every string is stripped
/// of control/bidi characters and length-capped; raw responses and URLs are
/// never retained.
class OnlineProductResult {
  static const int maxResults = 20;
  static const int maxQueryLength = 100;
  static const int maxNameLength = 120;
  static const int maxBrandLength = 80;
  static const int maxIngredientsLength = 4000;

  static final RegExp _controlAndBidiChars = RegExp(
    r'[\x00-\x1F\x7F\u200E\u200F\u202A-\u202E\u2066-\u2069]',
  );
  static final RegExp _whitespaceRuns = RegExp(r'\s+');
  static final RegExp _ingredientSeparators = RegExp(r'[,;\n]+');

  final String name;
  final String brand;
  final String ingredientsText;
  final int ingredientCount;
  final String sourceName;

  const OnlineProductResult({
    required this.name,
    required this.brand,
    required this.ingredientsText,
    required this.ingredientCount,
    required this.sourceName,
  });

  /// Builds a sanitized result from untrusted API strings, or returns `null`
  /// when the product name is empty after sanitization.
  static OnlineProductResult? fromUntrusted({
    required Object? rawName,
    required Object? rawBrand,
    required Object? rawIngredients,
    required String sourceName,
  }) {
    final name = sanitizeText(rawName, maxLength: maxNameLength);
    if (name.isEmpty) return null;
    final brand = sanitizeText(rawBrand, maxLength: maxBrandLength);
    final ingredients = sanitizeText(
      rawIngredients,
      maxLength: maxIngredientsLength,
    );
    final safeSource = sanitizeText(sourceName, maxLength: maxBrandLength);
    return OnlineProductResult(
      name: name,
      brand: brand,
      ingredientsText: ingredients,
      ingredientCount: countIngredients(ingredients),
      sourceName: safeSource.isEmpty ? 'Unknown source' : safeSource,
    );
  }

  /// Strips control & bidi override characters, collapses whitespace, trims,
  /// and clamps to [maxLength].
  static String sanitizeText(Object? raw, {required int maxLength}) {
    if (raw is! String || raw.isEmpty) return '';
    final cleaned = raw
        .replaceAll(_controlAndBidiChars, ' ')
        .replaceAll(_whitespaceRuns, ' ')
        .trim();
    if (cleaned.length <= maxLength) return cleaned;
    return cleaned.substring(0, maxLength).trimRight();
  }

  /// Sanitizes user search text before sending it in a query parameter.
  static String sanitizeQuery(String raw) =>
      sanitizeText(raw, maxLength: maxQueryLength);

  /// Counts non-empty ingredient tokens using the same delimiters as
  /// `IngredientDictionary.parseIngredientList`.
  static int countIngredients(String ingredientsText) {
    if (ingredientsText.trim().isEmpty) return 0;
    return ingredientsText
        .split(_ingredientSeparators)
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .length;
  }

  /// Combined product name for the single Add/Edit product name field without
  /// duplicating the brand when [name] already begins with [brand].
  String get displayName {
    if (brand.isEmpty) return name;
    final lowerName = name.toLowerCase();
    final lowerBrand = brand.toLowerCase();
    if (lowerName.startsWith(lowerBrand)) return name;
    final combined = '$brand $name';
    if (combined.length <= maxNameLength) return combined;
    return combined.substring(0, maxNameLength).trimRight();
  }
}

/// Container for one lookup search response and its source attribution.
class ProductLookupResponse {
  final List<OnlineProductResult> results;
  final String sourceName;

  const ProductLookupResponse({
    required this.results,
    required this.sourceName,
  });
}

/// Abstraction for online skincare product lookup providers (`AMPM-019`).
abstract class ProductLookupProvider {
  String get sourceName;
  String get sourceLicense;
  Future<ProductLookupResponse> search(String query);
}
