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

class ReminderSettings {
  static const ReminderTime defaultMorningTime =
      ReminderTime(hour: 7, minute: 30);
  static const ReminderTime defaultNightTime =
      ReminderTime(hour: 21, minute: 30);

  final bool morningEnabled;
  final ReminderTime morningTime;
  final bool nightEnabled;
  final ReminderTime nightTime;

  const ReminderSettings({
    this.morningEnabled = false,
    this.morningTime = defaultMorningTime,
    this.nightEnabled = false,
    this.nightTime = defaultNightTime,
  });

  ReminderSettings copyWith({
    bool? morningEnabled,
    ReminderTime? morningTime,
    bool? nightEnabled,
    ReminderTime? nightTime,
  }) {
    return ReminderSettings(
      morningEnabled: morningEnabled ?? this.morningEnabled,
      morningTime: morningTime ?? this.morningTime,
      nightEnabled: nightEnabled ?? this.nightEnabled,
      nightTime: nightTime ?? this.nightTime,
    );
  }

  Map<String, dynamic> toJson() => {
        'morningEnabled': morningEnabled,
        'morningTime': morningTime.toJson(),
        'nightEnabled': nightEnabled,
        'nightTime': nightTime.toJson(),
      };

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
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
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReminderSettings &&
        other.morningEnabled == morningEnabled &&
        other.morningTime == morningTime &&
        other.nightEnabled == nightEnabled &&
        other.nightTime == nightTime;
  }

  @override
  int get hashCode => Object.hash(
        morningEnabled,
        morningTime,
        nightEnabled,
        nightTime,
      );
}
