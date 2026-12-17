import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'package:survivor_app/services/transport_reminder_service.dart';

void main() {
  late tz.Location istanbul;
  late tz.TZDateTime now;

  setUpAll(() {
    tz_data.initializeTimeZones();
    istanbul = tz.getLocation('Europe/Istanbul');
  });

  setUp(() {
    now = tz.TZDateTime(istanbul, 2026, 12, 17, 12, 0);
  });

  tz.TZDateTime calculate(String departure, int minutes) {
    return TransportReminderService.calculateReminderTime(
      departureTime: departure,
      minutesBefore: minutes,
      now: now,
    );
  }

  int id({
    String user = 'user-a',
    String route = 'Bus|KM18',
    String origin = 'Sabanci University',
    String departure = '13:30',
    String date = '2026-12-17',
  }) {
    return TransportReminderService.reminderId(
      userId: user,
      routeKey: route,
      origin: origin,
      departureTime: departure,
      date: date,
    );
  }

  group('Reminder time calculation', () {
    test('01 - Five minutes before departure', () {
      expect(
        calculate('13:30', 5),
        tz.TZDateTime(istanbul, 2026, 12, 17, 13, 25),
      );
    });

    test('02 - Ten minutes before departure', () {
      expect(
        calculate('13:30', 10),
        tz.TZDateTime(istanbul, 2026, 12, 17, 13, 20),
      );
    });

    test('03 - Fifteen minutes before departure', () {
      expect(
        calculate('13:30', 15),
        tz.TZDateTime(istanbul, 2026, 12, 17, 13, 15),
      );
    });

    test('04 - Reminder crosses an hour boundary', () {
      expect(
        calculate('13:05', 15),
        tz.TZDateTime(istanbul, 2026, 12, 17, 12, 50),
      );
    });

    test('05 - Istanbul timezone is preserved', () {
      final result = calculate('13:30', 5);

      expect(result.location.name, 'Europe/Istanbul');
      expect(result.timeZoneOffset, const Duration(hours: 3));
    });

    test('06 - Past departure is rejected', () {
      expect(() => calculate('11:30', 5), throwsStateError);
    });

    test('07 - Future departure with past reminder is rejected', () {
      expect(() => calculate('12:08', 10), throwsStateError);
    });

    test('08 - Reminder equal to current time is rejected', () {
      expect(() => calculate('12:05', 5), throwsStateError);
    });

    test('09 - Future reminder is accepted', () {
      expect(
        calculate('12:06', 5),
        tz.TZDateTime(istanbul, 2026, 12, 17, 12, 1),
      );
    });

    test('10 - Unsupported reminder interval is rejected', () {
      expect(() => calculate('13:30', 20), throwsArgumentError);
    });

    test('11 - Invalid time format is rejected', () {
      expect(() => calculate('invalid', 5), throwsFormatException);
    });

    test('12 - Invalid hour is rejected', () {
      expect(() => calculate('25:30', 5), throwsFormatException);
    });

    test('13 - Invalid minute is rejected', () {
      expect(() => calculate('13:60', 5), throwsFormatException);
    });
  });

  group('Reminder identity', () {
    test('14 - Same departure has a stable ID', () {
      expect(id(), id());
    });

    test('15 - Different users have different IDs', () {
      expect(id(user: 'user-a'), isNot(id(user: 'user-b')));
    });

    test('16 - Different routes have different IDs', () {
      expect(id(route: 'Bus|KM18'), isNot(id(route: 'Shuttle|Kurtkoy')));
    });

    test('17 - Different directions have different IDs', () {
      expect(id(origin: 'Sabanci University'), isNot(id(origin: 'Kurtkoy')));
    });

    test('18 - Different departure times have different IDs', () {
      expect(id(departure: '13:30'), isNot(id(departure: '14:30')));
    });

    test('19 - Different dates have different IDs', () {
      expect(id(date: '2026-12-17'), isNot(id(date: '2026-12-18')));
    });

    test('20 - ID fits the nonnegative signed 32-bit range', () {
      expect(id(), inInclusiveRange(0, 2147483647));
    });
  });
}
