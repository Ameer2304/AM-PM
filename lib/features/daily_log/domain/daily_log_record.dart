/// Persisted checklist state for a single calendar date (`yyyy-MM-dd`).
class DailyLogRecord {
  final Set<int> amCheckedIds;
  final Set<int> pmCheckedIds;
  final bool done;

  const DailyLogRecord({
    this.amCheckedIds = const {},
    this.pmCheckedIds = const {},
    this.done = false,
  });

  /// Returns a copy of this record with the specified fields replaced.
  DailyLogRecord copyWith({
    Set<int>? amCheckedIds,
    Set<int>? pmCheckedIds,
    bool? done,
  }) {
    return DailyLogRecord(
      amCheckedIds: amCheckedIds ?? this.amCheckedIds,
      pmCheckedIds: pmCheckedIds ?? this.pmCheckedIds,
      done: done ?? this.done,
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
    return {
      'am': amList,
      'pm': pmList,
      'done': done,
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
    );
  }
}
