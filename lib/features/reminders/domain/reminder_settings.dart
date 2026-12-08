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
  static const ReminderTime defaultSunscreenReapplyTime =
      ReminderTime(hour: 13, minute: 0);
  static const ReminderTime defaultStreakReminderTime =
      ReminderTime(hour: 22, minute: 0);
  static const ReminderTime defaultWeekendMorningTime =
      ReminderTime(hour: 9, minute: 0);
  static const ReminderTime defaultWeekendNightTime =
      ReminderTime(hour: 22, minute: 0);
  static const ReminderTime defaultQuietHoursStart =
      ReminderTime(hour: 23, minute: 0);
  static const ReminderTime defaultQuietHoursEnd =
      ReminderTime(hour: 7, minute: 0);

  final bool morningEnabled;
  final ReminderTime morningTime;
  final bool nightEnabled;
  final ReminderTime nightTime;

  /// Optional separate Saturday/Sunday Morning & Night times (`AMPM-046`).
  final bool weekendTimesEnabled;
  final ReminderTime weekendMorningTime;
  final ReminderTime weekendNightTime;

  /// Optional quiet hours window (`AMPM-046`). Reminders scheduled inside
  /// quiet hours defer to [quietHoursEnd]; follow-up nudges inside quiet hours
  /// are suppressed.
  final bool quietHoursEnabled;
  final ReminderTime quietHoursStart;
  final ReminderTime quietHoursEnd;

  /// Optional 30-minute follow-up nudge if a Morning or Night slot is still
  /// unchecked (`AMPM-045`). Off by default.
  final bool followUpEnabled;

  /// Optional midday sunscreen reapply reminder (`AMPM-047`). Off by default.
  final bool sunscreenReapplyEnabled;
  final ReminderTime sunscreenReapplyTime;

  /// Optional evening "streak at risk" prompt (`AMPM-048`). Off by default.
  final bool streakReminderEnabled;
  final ReminderTime streakReminderTime;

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
    this.weekendTimesEnabled = false,
    this.weekendMorningTime = defaultWeekendMorningTime,
    this.weekendNightTime = defaultWeekendNightTime,
    this.quietHoursEnabled = false,
    this.quietHoursStart = defaultQuietHoursStart,
    this.quietHoursEnd = defaultQuietHoursEnd,
    this.followUpEnabled = false,
    this.sunscreenReapplyEnabled = false,
    this.sunscreenReapplyTime = defaultSunscreenReapplyTime,
    this.streakReminderEnabled = false,
    this.streakReminderTime = defaultStreakReminderTime,
    this.pausedUntil,
    this.pausedDates = const {},
  });

  static bool isWeekendWeekday(int weekday) =>
      weekday == DateTime.saturday || weekday == DateTime.sunday;

  ReminderTime morningTimeForWeekday(int weekday) =>
      weekendTimesEnabled && isWeekendWeekday(weekday)
          ? weekendMorningTime
          : morningTime;

  ReminderTime nightTimeForWeekday(int weekday) =>
      weekendTimesEnabled && isWeekendWeekday(weekday)
          ? weekendNightTime
          : nightTime;

  /// Returns `true` when [quietHoursEnabled] is on and [time] falls inside
  /// `[quietHoursStart, quietHoursEnd)` (handles overnight ranges such as
  /// `23:00..07:00`).
  bool isInQuietHours(ReminderTime time) {
    if (!quietHoursEnabled) return false;
    final start = quietHoursStart.hour * 60 + quietHoursStart.minute;
    final end = quietHoursEnd.hour * 60 + quietHoursEnd.minute;
    if (start == end) return false;
    final value = time.hour * 60 + time.minute;
    if (start < end) {
      return value >= start && value < end;
    }
    return value >= start || value < end;
  }

  /// If [time] falls inside quiet hours, defers it to [quietHoursEnd];
  /// otherwise returns [time] unchanged.
  ReminderTime resolveTimeOutsideQuietHours(ReminderTime time) =>
      isInQuietHours(time) ? quietHoursEnd : time;

  /// Effective Morning or Night reminder clock time for [weekday] (`1=Mon..7=Sun`)
  /// after applying optional weekend times and quiet hours.
  ReminderTime effectiveTimeFor({
    required int weekday,
    required bool isMorning,
  }) {
    final base = isMorning
        ? morningTimeForWeekday(weekday)
        : nightTimeForWeekday(weekday);
    return resolveTimeOutsideQuietHours(base);
  }

  /// Returns `true` if any reminder type is enabled.
  bool get hasAnyReminderEnabled =>
      morningEnabled ||
      nightEnabled ||
      sunscreenReapplyEnabled ||
      streakReminderEnabled;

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
    bool? weekendTimesEnabled,
    ReminderTime? weekendMorningTime,
    ReminderTime? weekendNightTime,
    bool? quietHoursEnabled,
    ReminderTime? quietHoursStart,
    ReminderTime? quietHoursEnd,
    bool? followUpEnabled,
    bool? sunscreenReapplyEnabled,
    ReminderTime? sunscreenReapplyTime,
    bool? streakReminderEnabled,
    ReminderTime? streakReminderTime,
    DateTime? pausedUntil,
    bool clearPausedUntil = false,
    Set<String>? pausedDates,
  }) {
    return ReminderSettings(
      morningEnabled: morningEnabled ?? this.morningEnabled,
      morningTime: morningTime ?? this.morningTime,
      nightEnabled: nightEnabled ?? this.nightEnabled,
      nightTime: nightTime ?? this.nightTime,
      weekendTimesEnabled: weekendTimesEnabled ?? this.weekendTimesEnabled,
      weekendMorningTime: weekendMorningTime ?? this.weekendMorningTime,
      weekendNightTime: weekendNightTime ?? this.weekendNightTime,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietHoursStart: quietHoursStart ?? this.quietHoursStart,
      quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
      followUpEnabled: followUpEnabled ?? this.followUpEnabled,
      sunscreenReapplyEnabled:
          sunscreenReapplyEnabled ?? this.sunscreenReapplyEnabled,
      sunscreenReapplyTime: sunscreenReapplyTime ?? this.sunscreenReapplyTime,
      streakReminderEnabled:
          streakReminderEnabled ?? this.streakReminderEnabled,
      streakReminderTime: streakReminderTime ?? this.streakReminderTime,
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
        if (weekendTimesEnabled) 'weekendTimesEnabled': true,
        if (weekendTimesEnabled ||
            weekendMorningTime != defaultWeekendMorningTime)
          'weekendMorningTime': weekendMorningTime.toJson(),
        if (weekendTimesEnabled || weekendNightTime != defaultWeekendNightTime)
          'weekendNightTime': weekendNightTime.toJson(),
        if (quietHoursEnabled) 'quietHoursEnabled': true,
        if (quietHoursEnabled || quietHoursStart != defaultQuietHoursStart)
          'quietHoursStart': quietHoursStart.toJson(),
        if (quietHoursEnabled || quietHoursEnd != defaultQuietHoursEnd)
          'quietHoursEnd': quietHoursEnd.toJson(),
        if (followUpEnabled) 'followUpEnabled': true,
        if (sunscreenReapplyEnabled) 'sunscreenReapplyEnabled': true,
        if (sunscreenReapplyEnabled ||
            sunscreenReapplyTime != defaultSunscreenReapplyTime)
          'sunscreenReapplyTime': sunscreenReapplyTime.toJson(),
        if (streakReminderEnabled) 'streakReminderEnabled': true,
        if (streakReminderEnabled ||
            streakReminderTime != defaultStreakReminderTime)
          'streakReminderTime': streakReminderTime.toJson(),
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
      weekendTimesEnabled: json['weekendTimesEnabled'] == true,
      weekendMorningTime: ReminderTime.fromJson(
        json['weekendMorningTime'],
        fallback: defaultWeekendMorningTime,
      ),
      weekendNightTime: ReminderTime.fromJson(
        json['weekendNightTime'],
        fallback: defaultWeekendNightTime,
      ),
      quietHoursEnabled: json['quietHoursEnabled'] == true,
      quietHoursStart: ReminderTime.fromJson(
        json['quietHoursStart'],
        fallback: defaultQuietHoursStart,
      ),
      quietHoursEnd: ReminderTime.fromJson(
        json['quietHoursEnd'],
        fallback: defaultQuietHoursEnd,
      ),
      followUpEnabled: json['followUpEnabled'] == true,
      sunscreenReapplyEnabled: json['sunscreenReapplyEnabled'] == true,
      sunscreenReapplyTime: ReminderTime.fromJson(
        json['sunscreenReapplyTime'],
        fallback: defaultSunscreenReapplyTime,
      ),
      streakReminderEnabled: json['streakReminderEnabled'] == true,
      streakReminderTime: ReminderTime.fromJson(
        json['streakReminderTime'],
        fallback: defaultStreakReminderTime,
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
        other.weekendTimesEnabled == weekendTimesEnabled &&
        other.weekendMorningTime == weekendMorningTime &&
        other.weekendNightTime == weekendNightTime &&
        other.quietHoursEnabled == quietHoursEnabled &&
        other.quietHoursStart == quietHoursStart &&
        other.quietHoursEnd == quietHoursEnd &&
        other.followUpEnabled == followUpEnabled &&
        other.sunscreenReapplyEnabled == sunscreenReapplyEnabled &&
        other.sunscreenReapplyTime == sunscreenReapplyTime &&
        other.streakReminderEnabled == streakReminderEnabled &&
        other.streakReminderTime == streakReminderTime &&
        other.pausedUntil == pausedUntil &&
        _setsEqual(other.pausedDates, pausedDates);
  }

  @override
  int get hashCode => Object.hash(
        morningEnabled,
        morningTime,
        nightEnabled,
        nightTime,
        weekendTimesEnabled,
        weekendMorningTime,
        weekendNightTime,
        quietHoursEnabled,
        quietHoursStart,
        quietHoursEnd,
        followUpEnabled,
        sunscreenReapplyEnabled,
        sunscreenReapplyTime,
        streakReminderEnabled,
        streakReminderTime,
        pausedUntil,
        Object.hashAllUnordered(pausedDates),
      );
}
