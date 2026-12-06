/// Maximum number of user-defined entries in the avoid list.
const int maxAvoidListEntries = 20;

/// Maximum character length of a single avoid-list entry (after trimming).
const int maxAvoidEntryLength = 40;

/// Reason an avoid-list addition was rejected.
enum AvoidListValidationError {
  empty('Enter an ingredient to avoid.'),
  tooLong('Use 40 characters or fewer.'),
  duplicate('Already on your avoid list.'),
  limitReached('You can save up to 20 entries.');

  final String message;
  const AvoidListValidationError(this.message);
}

/// Pure-Dart validation, matching, and backup parsing rules for the user's
/// custom ingredient avoid list.
///
/// Informational only: never blocks saving and never alters routine plans.
class AvoidListRules {
  const AvoidListRules._();

  /// Validates [raw] for insertion into [current]. Returns either the trimmed
  /// entry or a validation error.
  static ({String? value, AvoidListValidationError? error}) validateAdd(
    List<String> current,
    String raw,
  ) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return (value: null, error: AvoidListValidationError.empty);
    }
    if (trimmed.length > maxAvoidEntryLength) {
      return (value: null, error: AvoidListValidationError.tooLong);
    }
    final lower = trimmed.toLowerCase();
    if (current.any((e) => e.toLowerCase() == lower)) {
      return (value: null, error: AvoidListValidationError.duplicate);
    }
    if (current.length >= maxAvoidListEntries) {
      return (value: null, error: AvoidListValidationError.limitReached);
    }
    return (value: trimmed, error: null);
  }

  /// Returns entries from [avoidList] that appear as a case-insensitive
  /// substring of [name] or [note].
  static List<String> findMatches({
    required List<String> avoidList,
    required String name,
    String? note,
  }) {
    if (avoidList.isEmpty) return const <String>[];
    final nameLower = name.toLowerCase();
    final noteLower = (note ?? '').toLowerCase();
    if (nameLower.trim().isEmpty && noteLower.trim().isEmpty) {
      return const <String>[];
    }
    final matches = <String>[];
    for (final entry in avoidList) {
      final needle = entry.trim().toLowerCase();
      if (needle.isEmpty) continue;
      if (nameLower.contains(needle) || noteLower.contains(needle)) {
        matches.add(entry);
      }
    }
    return List<String>.unmodifiable(matches);
  }

  /// Neutral display line shown on the product form when matches exist.
  static String? formatMatchLine(List<String> matches) {
    if (matches.isEmpty) return null;
    return 'Matches your avoid list: ${matches.join(', ')}';
  }

  /// Strictly parses a decoded JSON list for both backups and Hive storage.
  /// Returns `null` if [raw] is not a valid list of up to 20 trimmed,
  /// non-empty, <= 40-char, case-insensitive unique strings.
  static List<String>? tryParseList(dynamic raw) {
    if (raw is! List) return null;
    if (raw.length > maxAvoidListEntries) return null;
    final parsed = <String>[];
    final seenLower = <String>{};
    for (final item in raw) {
      if (item is! String) return null;
      final trimmed = item.trim();
      if (trimmed.isEmpty || trimmed.length > maxAvoidEntryLength) {
        return null;
      }
      if (!seenLower.add(trimmed.toLowerCase())) {
        return null;
      }
      parsed.add(trimmed);
    }
    return List<String>.unmodifiable(parsed);
  }
}
