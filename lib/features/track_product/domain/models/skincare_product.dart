import '../entities/expiry_reminder.dart';

/// Product category that determines layering order in AM/PM routines.
enum ProductType {
  cleanser('Cleanser'),
  toner('Toner'),
  serum('Serum'),
  treatment('Treatment'),
  moisturizer('Moisturizer'),
  sunscreen('Sunscreen'),
  mask('Mask');

  final String label;
  const ProductType(this.label);

  String toJson() => name;

  static ProductType fromJson(dynamic jsonValue) {
    if (jsonValue is String) {
      for (final type in ProductType.values) {
        if (type.name == jsonValue) {
          return type;
        }
      }
    }
    return ProductType.serum;
  }
}

/// Preferred time of day for applying a product.
enum UseTime {
  am('AM', 'AM'),
  pm('PM', 'PM'),
  both('Both', 'AM+PM');

  final String label;
  final String chipLabel;
  const UseTime(this.label, this.chipLabel);

  String toJson() => name;

  static UseTime fromJson(dynamic jsonValue) {
    if (jsonValue is String) {
      for (final time in UseTime.values) {
        if (time.name == jsonValue) {
          return time;
        }
      }
    }
    return UseTime.both;
  }
}

/// Active ingredients tracked for routine scheduling and clash avoidance.
enum ActiveIngredient {
  retinol('Retinol'),
  niacinamide('Niacinamide'),
  alphaArbutin('Alpha arbutin'),
  centella('Centella'),
  aha('AHA');

  final String label;
  const ActiveIngredient(this.label);

  String toJson() => name;

  static ActiveIngredient? tryFromJson(dynamic jsonValue) {
    if (jsonValue is String) {
      for (final ingredient in ActiveIngredient.values) {
        if (ingredient.name == jsonValue) {
          return ingredient;
        }
      }
    }
    return null;
  }
}

/// Display-only lifecycle status for organizing products on the shelf.
/// Does not affect routine generation, widget text, or reminders.
enum ProductStatus {
  active('Active'),
  finished('Finished'),
  paused('Paused');

  final String label;
  const ProductStatus(this.label);

  String toJson() => label;

  static ProductStatus? tryFromJson(dynamic jsonValue) {
    if (jsonValue is String) {
      for (final status in ProductStatus.values) {
        if (status.label == jsonValue) {
          return status;
        }
      }
    }
    return null;
  }

  /// Lenient local-storage parser: missing or unknown values read as [active].
  static ProductStatus parseLenient(dynamic jsonValue) =>
      tryFromJson(jsonValue) ?? ProductStatus.active;
}

/// A skincare product stored on the user's shelf.
class SkinCareProduct {
  /// Inclusive lower bound for valid product IDs.
  static const int minProductId = 1;

  /// Inclusive upper bound for valid product IDs (`2147483000` and above are
  /// reserved for weekday routine reminder notifications).
  static const int maxProductId = 2147482999;

  /// Maximum allowed length (in characters) for an optional product step note.
  static const int maxNoteLength = 80;

  /// Maximum allowed length (in characters) for an optional display-only
  /// active concentration label (e.g. `"0.5%"`, `"10% AHA"`).
  static const int maxConcentrationLength = 20;

  /// Inclusive bounds for an optional product rating (`null` means unrated).
  static const int minRating = 1;
  static const int maxRating = 5;

  /// Inclusive bounds for an optional in-app step wait timer in whole minutes
  /// (`0` means no wait timer).
  static const int minWaitMinutes = 0;
  static const int maxWaitMinutes = 10;

  /// Returns `true` when [value] is an integer rating in `1..5`.
  static bool isValidRating(int value) =>
      value >= minRating && value <= maxRating;

  /// Returns `true` when [value] is an integer wait duration in `0..10` min.
  static bool isValidWaitMinutes(int value) =>
      value >= minWaitMinutes && value <= maxWaitMinutes;

  /// Validates a constructor wait duration, throwing [ArgumentError] if
  /// outside `0..10`.
  static int normalizeWaitMinutes(int raw) {
    if (!isValidWaitMinutes(raw)) {
      throw ArgumentError.value(
        raw,
        'waitMinutes',
        'Wait time must be between $minWaitMinutes and $maxWaitMinutes minutes.',
      );
    }
    return raw;
  }

  /// Lenient local-storage parser: missing, null, non-int, or out-of-range
  /// values read as `0` (no timer) without crashing.
  static int parseWaitMinutesLenient(dynamic raw) {
    if (raw is int && isValidWaitMinutes(raw)) return raw;
    return 0;
  }

  /// Lenient local-storage parser for the optional testing flag: missing or
  /// non-bool values read as `false` without crashing.
  static bool parseTestingLenient(dynamic raw) => raw is bool ? raw : false;

  static final RegExp _dateOnlyPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
  static final RegExp _priceInputPattern =
      RegExp(r'^(?:(\d{1,9})(?:\.(\d{1,2}))?|\.(\d{1,2}))$');

  /// Returns `true` when [value] is a non-negative integer cents amount.
  static bool isValidPriceCents(int value) => value >= 0;

  /// Validates an optional constructor price in whole cents, throwing
  /// [ArgumentError] if negative.
  static int? normalizePriceCents(int? raw) {
    if (raw == null) return null;
    if (!isValidPriceCents(raw)) {
      throw ArgumentError.value(
        raw,
        'priceCents',
        'Product price must be 0 or greater.',
      );
    }
    return raw;
  }

  /// Lenient local-storage parser: missing, null, negative, or non-int values
  /// read as `null` without crashing.
  static int? parsePriceCentsLenient(dynamic raw) {
    if (raw is int && isValidPriceCents(raw)) return raw;
    return null;
  }

  /// Parses a user-entered decimal price string (e.g. `"49.90"`, `"45"`,
  /// `"0.5"`) into whole cents. Returns `null` for empty or invalid text.
  static int? tryParsePriceInput(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final match = _priceInputPattern.firstMatch(trimmed);
    if (match == null) return null;
    final wholeStr = match.group(1) ?? '0';
    final fracStr = (match.group(2) ?? match.group(3) ?? '').padRight(2, '0');
    final whole = int.tryParse(wholeStr);
    final frac = int.tryParse(fracStr);
    if (whole == null || frac == null) return null;
    return whole * 100 + frac;
  }

  /// Formats whole cents for a numeric text field (e.g. `4990` -> `"49.90"`).
  static String formatPriceInput(int cents) {
    final whole = cents ~/ 100;
    final frac = (cents % 100).toString().padLeft(2, '0');
    return '$whole.$frac';
  }

  /// Formats whole cents for display with a free-form currency label.
  static String formatPriceDisplay(int cents, {String currency = 'RM'}) {
    final prefix = currency.trim();
    final amount = formatPriceInput(cents);
    return prefix.isEmpty ? amount : '$prefix $amount';
  }

  /// Formats a calendar date as ISO `yyyy-MM-dd`.
  static String formatDateOnly(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Parses a strict ISO `yyyy-MM-dd` date string into a local date-only
  /// [DateTime], returning `null` if invalid or non-calendar (e.g. Feb 30).
  static DateTime? tryParseDateOnly(dynamic raw) {
    if (raw is! String) return null;
    final match = _dateOnlyPattern.firstMatch(raw);
    if (match == null) return null;
    final y = int.tryParse(match.group(1)!);
    final m = int.tryParse(match.group(2)!);
    final d = int.tryParse(match.group(3)!);
    if (y == null || m == null || d == null) return null;
    final dt = DateTime(y, m, d);
    if (dt.year != y || dt.month != m || dt.day != d) return null;
    return dt;
  }

  static DateTime? _normalizeDateOnly(DateTime? date) =>
      date == null ? null : DateTime(date.year, date.month, date.day);

  /// Validates an optional constructor rating, throwing [ArgumentError] if
  /// non-null and outside `1..5`.
  static int? normalizeRating(int? raw) {
    if (raw == null) return null;
    if (!isValidRating(raw)) {
      throw ArgumentError.value(
        raw,
        'rating',
        'Product rating must be between $minRating and $maxRating.',
      );
    }
    return raw;
  }

  /// Lenient local-storage parser: missing, null, non-int, or out-of-range
  /// values read as `null` (unrated) without crashing.
  static int? parseRatingLenient(dynamic raw) {
    if (raw is int && isValidRating(raw)) return raw;
    return null;
  }

  /// Trims [raw] and returns `null` when empty. Throws [ArgumentError] if the
  /// trimmed value exceeds [maxConcentrationLength] characters.
  static String? normalizeConcentration(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.length > maxConcentrationLength) {
      throw ArgumentError.value(
        raw,
        'concentration',
        'Active concentration must be at most $maxConcentrationLength characters.',
      );
    }
    return trimmed;
  }

  /// Lenient local-storage parser: missing, null, non-string, empty, or
  /// over-length values read as `null` without crashing.
  static String? parseConcentrationLenient(dynamic raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.length > maxConcentrationLength) return null;
    return trimmed;
  }

  /// Trims [raw] and returns `null` when empty. Throws [ArgumentError] if the
  /// trimmed value exceeds [maxNoteLength] characters.
  static String? normalizeNote(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.length > maxNoteLength) {
      throw ArgumentError.value(
        raw,
        'note',
        'Product note must be at most $maxNoteLength characters.',
      );
    }
    return trimmed;
  }

  /// Returns true when [id] lies inside the allowed product ID range.
  static bool isValidId(int id) => id >= minProductId && id <= maxProductId;

  static int _lastGeneratedId = 0;

  /// Generates a unique positive integer ID in `[minProductId, maxProductId]`
  /// used for both persistence and expiry notification scheduling.
  static int generateId({Iterable<int> existingIds = const []}) {
    final used = existingIds.toSet();
    var candidate =
        (DateTime.now().microsecondsSinceEpoch % maxProductId) + 1;
    if (candidate <= _lastGeneratedId) {
      candidate =
          _lastGeneratedId >= maxProductId ? minProductId : _lastGeneratedId + 1;
    }
    while (used.contains(candidate)) {
      candidate = candidate >= maxProductId ? minProductId : candidate + 1;
    }
    _lastGeneratedId = candidate;
    return candidate;
  }

  final int id;
  final String name;
  final ProductType type;
  final UseTime useTime;
  final Set<ActiveIngredient> actives;
  final DateTime? openedDate;
  final DateTime? expiryDate;
  final ExpiryReminder? expiryReminder;
  final String? note;
  final int? rating;
  final int waitMinutes;
  final bool testing;
  final ProductStatus status;
  final int? priceCents;
  final DateTime? purchasedOn;
  final String? concentration;

  SkinCareProduct({
    int? id,
    required this.name,
    this.type = ProductType.serum,
    this.useTime = UseTime.both,
    Set<ActiveIngredient>? actives,
    this.openedDate,
    this.expiryDate,
    ExpiryReminder? expiryReminder,
    String? note,
    int? rating,
    int waitMinutes = 0,
    this.testing = false,
    this.status = ProductStatus.active,
    int? priceCents,
    DateTime? purchasedOn,
    String? concentration,
  })  : id = id ?? generateId(),
        actives = Set<ActiveIngredient>.unmodifiable(actives ?? const {}),
        expiryReminder = expiryDate != null ? expiryReminder : null,
        note = normalizeNote(note),
        rating = normalizeRating(rating),
        waitMinutes = normalizeWaitMinutes(waitMinutes),
        priceCents = normalizePriceCents(priceCents),
        purchasedOn = _normalizeDateOnly(purchasedOn),
        concentration = normalizeConcentration(concentration);

  /// Returns a copy of this product with the provided fields replaced.
  SkinCareProduct copyWith({
    int? id,
    String? name,
    ProductType? type,
    UseTime? useTime,
    Set<ActiveIngredient>? actives,
    DateTime? openedDate,
    bool clearOpenedDate = false,
    DateTime? expiryDate,
    bool clearExpiryDate = false,
    ExpiryReminder? expiryReminder,
    bool clearExpiryReminder = false,
    String? note,
    bool clearNote = false,
    int? rating,
    bool clearRating = false,
    int? waitMinutes,
    bool? testing,
    ProductStatus? status,
    int? priceCents,
    bool clearPriceCents = false,
    DateTime? purchasedOn,
    bool clearPurchasedOn = false,
    String? concentration,
    bool clearConcentration = false,
  }) {
    final nextExpiryDate =
        clearExpiryDate ? null : (expiryDate ?? this.expiryDate);
    final nextExpiryReminder = nextExpiryDate == null || clearExpiryReminder
        ? null
        : (expiryReminder ?? this.expiryReminder);
    return SkinCareProduct(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      useTime: useTime ?? this.useTime,
      actives: actives ?? this.actives,
      openedDate: clearOpenedDate ? null : (openedDate ?? this.openedDate),
      expiryDate: nextExpiryDate,
      expiryReminder: nextExpiryReminder,
      note: clearNote ? null : (note ?? this.note),
      rating: clearRating ? null : (rating ?? this.rating),
      waitMinutes: waitMinutes ?? this.waitMinutes,
      testing: testing ?? this.testing,
      status: status ?? this.status,
      priceCents: clearPriceCents ? null : (priceCents ?? this.priceCents),
      purchasedOn: clearPurchasedOn ? null : (purchasedOn ?? this.purchasedOn),
      concentration:
          clearConcentration ? null : (concentration ?? this.concentration),
    );
  }

  /// Serializes this product to a JSON map for Hive storage.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'type': type.toJson(),
      'useTime': useTime.toJson(),
      'actives': actives.map((e) => e.toJson()).toList(),
      if (openedDate != null) 'openedDate': openedDate!.millisecondsSinceEpoch,
      if (expiryDate != null) 'expiryDate': expiryDate!.millisecondsSinceEpoch,
      if (expiryDate != null && expiryReminder != null)
        'expiryReminder': expiryReminder!.toJson(),
      if (note != null) 'note': note,
      if (rating != null) 'rating': rating,
      if (waitMinutes > 0) 'waitMinutes': waitMinutes,
      if (testing) 'testing': true,
      if (status != ProductStatus.active) 'status': status.toJson(),
      if (priceCents != null) 'priceCents': priceCents,
      if (purchasedOn != null) 'purchasedOn': formatDateOnly(purchasedOn!),
      if (concentration != null) 'concentration': concentration,
    };
  }

  /// Deserializes a product from stored JSON, applying safe defaults for
  /// legacy records missing newer fields.
  factory SkinCareProduct.fromJson(Map<String, dynamic> json) {
    final parsedExpiryDate = json['expiryDate'] is int
        ? DateTime.fromMillisecondsSinceEpoch(json['expiryDate'] as int)
        : null;
    final parsedOpenedDate = json['openedDate'] is int
        ? DateTime.fromMillisecondsSinceEpoch(json['openedDate'] as int)
        : null;

    final rawNote = json['note'];
    if (json.containsKey('note') && rawNote != null && rawNote is! String) {
      throw ArgumentError.value(
        rawNote,
        'note',
        'Product note must be a string.',
      );
    }

    final Set<ActiveIngredient> parsedActives = {};
    final rawActives = json['actives'];
    if (rawActives is List) {
      for (final item in rawActives) {
        final ingredient = ActiveIngredient.tryFromJson(item);
        if (ingredient != null) {
          parsedActives.add(ingredient);
        }
      }
    }

    return SkinCareProduct(
      id: json['id'] is int ? json['id'] as int : generateId(),
      name: (json['name'] as String?) ?? '',
      type: ProductType.fromJson(json['type']),
      useTime: UseTime.fromJson(json['useTime']),
      actives: parsedActives,
      openedDate: parsedOpenedDate,
      expiryDate: parsedExpiryDate,
      expiryReminder: parsedExpiryDate != null
          ? ExpiryReminder.tryFromJson(json['expiryReminder'])
          : null,
      note: rawNote as String?,
      rating: parseRatingLenient(json['rating']),
      waitMinutes: parseWaitMinutesLenient(json['waitMinutes']),
      testing: parseTestingLenient(json['testing']),
      status: ProductStatus.parseLenient(json['status']),
      priceCents: parsePriceCentsLenient(json['priceCents']),
      purchasedOn: tryParseDateOnly(json['purchasedOn']),
      concentration: parseConcentrationLenient(json['concentration']),
    );
  }
}
