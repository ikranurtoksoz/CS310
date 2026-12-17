class TransportDay {
  TransportDay._();

  static const String weekday = 'Weekday';
  static const String saturday = 'Saturday';
  static const String sunday = 'Sunday';

  // Legacy support for existing mock schedules.
  static const String weekend = 'Weekend';

  static const List<String> options = [weekday, saturday, sunday];

  static String fromDate(DateTime date) {
    if (date.weekday == DateTime.saturday) {
      return saturday;
    }

    if (date.weekday == DateTime.sunday) {
      return sunday;
    }

    return weekday;
  }

  static String? fromIettCode(String code) {
    switch (code) {
      case 'H':
        return weekday;
      case 'C':
        return saturday;
      case 'P':
        return sunday;
      default:
        return null;
    }
  }

  static bool matches(String scheduleDay, String selectedDay) {
    if (scheduleDay == selectedDay) {
      return true;
    }

    return scheduleDay == weekend &&
        (selectedDay == saturday || selectedDay == sunday);
  }

  static bool isToday(String scheduleDay, {DateTime? now}) {
    return matches(scheduleDay, fromDate(now ?? DateTime.now()));
  }
}
