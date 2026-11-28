/// Lead-time options for scheduling a product expiry notification.
enum ExpiryReminder {
  oneWeekBefore("1 week before"),
  twoWeeksBefore("2 weeks before"),
  oneMonthBefore("1 month before");

  final String value;
  const ExpiryReminder(this.value);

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
