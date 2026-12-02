/// Lead-time options for scheduling a product expiry notification.
enum ExpiryReminder {
  oneWeekBefore("1 week before", Duration(days: 7)),
  twoWeeksBefore("2 weeks before", Duration(days: 14)),
  oneMonthBefore("1 month before", Duration(days: 30));

  final String value;
  final Duration period;
  const ExpiryReminder(this.value, this.period);

  String toJson() {
    return value;
  }

  static ExpiryReminder fromJson(String jsonValue) {
    return ExpiryReminder.values.firstWhere((e) => e.value == jsonValue,
        orElse: () => throw ArgumentError(
            "Invalid string for ExpiryReminder: $jsonValue"));
  }

  static ExpiryReminder? tryFromJson(dynamic jsonValue) {
    if (jsonValue is! String) return null;
    for (final reminder in ExpiryReminder.values) {
      if (reminder.value == jsonValue || reminder.name == jsonValue) {
        return reminder;
      }
    }
    return null;
  }
}
