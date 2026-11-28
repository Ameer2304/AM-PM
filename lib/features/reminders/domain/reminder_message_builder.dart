import 'package:am_pm/features/routine/domain/routine_models.dart';

/// Title and body text for a scheduled routine reminder notification.
class ReminderMessage {
  final String title;
  final String body;

  const ReminderMessage({
    required this.title,
    required this.body,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReminderMessage &&
        other.title == title &&
        other.body == body;
  }

  @override
  int get hashCode => Object.hash(title, body);

  @override
  String toString() => 'ReminderMessage(title: $title, body: $body)';
}

/// Pure Dart helper for routine reminder notification IDs and message text.
class ReminderMessageBuilder {
  const ReminderMessageBuilder._();

  static const int idBase = 2147483000;
  static const int morningSlot = 0;
  static const int nightSlot = 1;

  /// Fixed notification ID for [weekday] (1=Mon..7=Sun) and [slot]
  /// (0=morning, 1=night). Never collides with product expiry IDs.
  static int notificationId({
    required int weekday,
    required int slot,
  }) {
    if (weekday < 1 || weekday > 7) {
      throw RangeError.range(weekday, 1, 7, 'weekday');
    }
    if (slot != morningSlot && slot != nightSlot) {
      throw ArgumentError.value(slot, 'slot', 'Must be 0 (morning) or 1 (night)');
    }
    return idBase + weekday * 2 + slot;
  }

  /// All 14 notification IDs owned by the daily routine reminders feature.
  static List<int> allReminderIds() {
    return [
      for (var weekday = 1; weekday <= 7; weekday++) ...[
        notificationId(weekday: weekday, slot: morningSlot),
        notificationId(weekday: weekday, slot: nightSlot),
      ],
    ];
  }

  /// Builds notification title and body for [dayRoutine] and slot ([isMorning]).
  /// Returns null when that slot has no steps so nothing is scheduled.
  static ReminderMessage? build({
    required DayRoutine dayRoutine,
    required bool isMorning,
  }) {
    final steps = isMorning ? dayRoutine.am : dayRoutine.pm;
    if (steps.isEmpty) return null;

    final title =
        isMorning ? 'Morning routine' : 'Night routine: ${dayRoutine.pmLabel}';
    final body = steps.map((step) => step.product.name).join(' > ');

    return ReminderMessage(title: title, body: body);
  }
}
