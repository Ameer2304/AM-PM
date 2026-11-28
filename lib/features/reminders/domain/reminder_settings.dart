/// Local clock time (24-hour [hour] and [minute]) for a daily reminder.
class ReminderTime {
  final int hour;
  final int minute;

  const ReminderTime({
    required this.hour,
    required this.minute,
  })  : assert(hour >= 0 && hour <= 23),
        assert(minute >= 0 && minute <= 59);

  Map<String, dynamic> toJson() => {
        'hour': hour,
        'minute': minute,
      };

  factory ReminderTime.fromJson(
    dynamic raw, {
    required ReminderTime fallback,
  }) {
    if (raw is! Map) return fallback;
    final h = raw['hour'];
    final m = raw['minute'];
    if (h is int && m is int && h >= 0 && h <= 23 && m >= 0 && m <= 59) {
      return ReminderTime(hour: h, minute: m);
    }
    return fallback;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReminderTime &&
        other.hour == hour &&
        other.minute == minute;
  }

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

/// User preferences for Morning/Night routine reminders and pause windows.
class ReminderSettings {
  static const ReminderTime defaultMorningTime =
      ReminderTime(hour: 7, minute: 30);
  static const ReminderTime defaultNightTime =
      ReminderTime(hour: 21, minute: 30);

  final bool morningEnabled;
  final ReminderTime morningTime;
  final bool nightEnabled;
  final ReminderTime nightTime;

  /// First local calendar date on which reminders resume (midnight).
  /// Null when reminders are not paused.
  final DateTime? pausedUntil;

  /// Calendar date keys ("yyyy-MM-dd") covered by pauses, used so paused days
  /// do not break streaks.
  final Set<String> pausedDates;

  const ReminderSettings({
    this.morningEnabled = false,
    this.morningTime = defaultMorningTime,
    this.nightEnabled = false,
    this.nightTime = defaultNightTime,
    this.pausedUntil,
    this.pausedDates = const {},
  });

  /// Returns true when [now] falls on a calendar day before [pausedUntil].
  bool isPausedOn(DateTime now) {
    final until = pausedUntil;
    if (until == null) return false;
    final today = DateTime(now.year, now.month, now.day);
    final resumeDay = DateTime(until.year, until.month, until.day);
    return today.isBefore(resumeDay);
  }

  /// Returns a copy of these settings with the given fields updated.
  ReminderSettings copyWith({
    bool? morningEnabled,
    ReminderTime? morningTime,
    bool? nightEnabled,
    ReminderTime? nightTime,
    DateTime? pausedUntil,
    bool clearPausedUntil = false,
    Set<String>? pausedDates,
  }) {
    return ReminderSettings(
      morningEnabled: morningEnabled ?? this.morningEnabled,
      morningTime: morningTime ?? this.morningTime,
      nightEnabled: nightEnabled ?? this.nightEnabled,
      nightTime: nightTime ?? this.nightTime,
      pausedUntil: clearPausedUntil ? null : (pausedUntil ?? this.pausedUntil),
      pausedDates: pausedDates != null
          ? Set<String>.unmodifiable(pausedDates)
          : this.pausedDates,
    );
  }

  static String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? _parseDate(dynamic raw) {
    if (raw is! String) return null;
    final parts = raw.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  /// Serializes these settings to a JSON map for Hive storage.
  Map<String, dynamic> toJson() => {
        'morningEnabled': morningEnabled,
        'morningTime': morningTime.toJson(),
        'nightEnabled': nightEnabled,
        'nightTime': nightTime.toJson(),
        if (pausedUntil != null) 'pausedUntil': _formatDate(pausedUntil!),
        if (pausedDates.isNotEmpty)
          'pausedDates': (pausedDates.toList()..sort()),
      };

  /// Deserializes reminder settings from stored JSON with safe fallbacks.
  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    final rawDates = json['pausedDates'];
    final parsedDates = <String>{};
    if (rawDates is List) {
      for (final item in rawDates) {
        if (item is String && item.isNotEmpty) {
          parsedDates.add(item);
        }
      }
    }

    return ReminderSettings(
      morningEnabled: json['morningEnabled'] == true,
      morningTime: ReminderTime.fromJson(
        json['morningTime'],
        fallback: defaultMorningTime,
      ),
      nightEnabled: json['nightEnabled'] == true,
      nightTime: ReminderTime.fromJson(
        json['nightTime'],
        fallback: defaultNightTime,
      ),
      pausedUntil: _parseDate(json['pausedUntil']),
      pausedDates: Set<String>.unmodifiable(parsedDates),
    );
  }

  static bool _setsEqual(Set<String> a, Set<String> b) {
    if (a.length != b.length) return false;
    for (final v in a) {
      if (!b.contains(v)) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReminderSettings &&
        other.morningEnabled == morningEnabled &&
        other.morningTime == morningTime &&
        other.nightEnabled == nightEnabled &&
        other.nightTime == nightTime &&
        other.pausedUntil == pausedUntil &&
        _setsEqual(other.pausedDates, pausedDates);
  }

  @override
  int get hashCode => Object.hash(
        morningEnabled,
        morningTime,
        nightEnabled,
        nightTime,
        pausedUntil,
        Object.hashAllUnordered(pausedDates),
      );
}
