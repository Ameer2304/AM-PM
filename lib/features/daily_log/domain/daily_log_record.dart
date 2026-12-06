/// Fixed set of optional skip reason tags in canonical display order.
const List<String> kSkipReasons = [
  'Tired',
  'Irritated skin',
  'Travelling',
  'Out of product',
  'Forgot',
  'Other',
];

/// Fixed set of optional daily skin check-in tags in canonical display order.
const List<String> kSkinCheckInTags = [
  'Calm',
  'Oily',
  'Dry',
  'Irritated',
  'Breakout',
  'Dull',
];

/// Persisted checklist state for a single calendar date (`yyyy-MM-dd`).
class DailyLogRecord {
  final Set<int> amCheckedIds;
  final Set<int> pmCheckedIds;
  final bool done;
  final String? skipReason;
  final Set<String> skinCheckIn;

  const DailyLogRecord({
    this.amCheckedIds = const {},
    this.pmCheckedIds = const {},
    this.done = false,
    this.skipReason,
    this.skinCheckIn = const {},
  });

  /// Returns `true` when [raw] is one of the fixed [kSkipReasons] strings.
  static bool isValidSkipReason(dynamic raw) =>
      raw is String && kSkipReasons.contains(raw);

  /// Lenient local-storage parser: missing/null reads as `null`; any unknown
  /// stored value reads as `'Other'` without crashing.
  static String? parseSkipReasonLenient(dynamic raw) {
    if (raw == null) return null;
    if (raw is String && kSkipReasons.contains(raw)) return raw;
    return 'Other';
  }

  /// Returns `true` when [raw] is one of the fixed [kSkinCheckInTags] strings.
  static bool isValidSkinCheckInTag(dynamic raw) =>
      raw is String && kSkinCheckInTags.contains(raw);

  /// Strict validator for backups: [raw] must be a list containing only strings
  /// from [kSkinCheckInTags].
  static bool isValidSkinCheckInList(dynamic raw) {
    if (raw is! List) return false;
    for (final item in raw) {
      if (!isValidSkinCheckInTag(item)) return false;
    }
    return true;
  }

  /// Lenient local-storage parser: missing/null/non-list reads as empty;
  /// unknown or non-string tags are ignored without crashing.
  static Set<String> parseSkinCheckInLenient(dynamic raw) {
    if (raw is! List) return const {};
    final tags = <String>{};
    for (final item in raw) {
      if (isValidSkinCheckInTag(item)) {
        tags.add(item as String);
      }
    }
    if (tags.isEmpty) return const {};
    return Set<String>.unmodifiable(tags);
  }

  /// Selected skin check-in tags in canonical [kSkinCheckInTags] display order.
  List<String> get sortedSkinCheckIn => [
        for (final tag in kSkinCheckInTags)
          if (skinCheckIn.contains(tag)) tag,
      ];

  /// Returns a copy of this record with the specified fields replaced.
  DailyLogRecord copyWith({
    Set<int>? amCheckedIds,
    Set<int>? pmCheckedIds,
    bool? done,
    String? skipReason,
    bool clearSkipReason = false,
    Set<String>? skinCheckIn,
  }) {
    return DailyLogRecord(
      amCheckedIds: amCheckedIds ?? this.amCheckedIds,
      pmCheckedIds: pmCheckedIds ?? this.pmCheckedIds,
      done: done ?? this.done,
      skipReason: clearSkipReason ? null : (skipReason ?? this.skipReason),
      skinCheckIn: skinCheckIn ?? this.skinCheckIn,
    );
  }

  /// A day is done when at least one section has steps and every section that
  /// has steps is completely checked.
  static bool computeDone({
    required Iterable<int> amPlanIds,
    required Iterable<int> pmPlanIds,
    required Set<int> amCheckedIds,
    required Set<int> pmCheckedIds,
  }) {
    final amIds = amPlanIds.toSet();
    final pmIds = pmPlanIds.toSet();
    if (amIds.isEmpty && pmIds.isEmpty) return false;

    final amDone = amIds.isEmpty || amIds.every(amCheckedIds.contains);
    final pmDone = pmIds.isEmpty || pmIds.every(pmCheckedIds.contains);
    return amDone && pmDone;
  }

  /// Serializes this daily record to a JSON map for Hive storage.
  Map<String, dynamic> toJson() {
    final amList = amCheckedIds.toList()..sort();
    final pmList = pmCheckedIds.toList()..sort();
    final checkInList = sortedSkinCheckIn;
    return {
      'am': amList,
      'pm': pmList,
      'done': done,
      if (skipReason != null) 'skipReason': skipReason,
      if (checkInList.isNotEmpty) 'skinCheckIn': checkInList,
    };
  }

  /// Deserializes a daily record from stored JSON.
  factory DailyLogRecord.fromJson(Map<String, dynamic> json) {
    Set<int> parseIds(dynamic raw) {
      if (raw is! List) return const {};
      final ids = <int>{};
      for (final item in raw) {
        if (item is int) {
          ids.add(item);
        }
      }
      return ids;
    }

    return DailyLogRecord(
      amCheckedIds: parseIds(json['am']),
      pmCheckedIds: parseIds(json['pm']),
      done: json['done'] == true,
      skipReason: parseSkipReasonLenient(json['skipReason']),
      skinCheckIn: parseSkinCheckInLenient(json['skinCheckIn']),
    );
  }
}
