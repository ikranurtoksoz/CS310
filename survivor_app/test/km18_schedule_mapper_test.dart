import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/services/km18_schedule_mapper.dart';

Map<String, dynamic> record({
  String route = 'KM18',
  String variant = 'KM18_G_D0',
  String direction = 'G',
  String day = 'H',
  String service = 'Normal',
  String time = '08:00',
}) {
  return {
    'route_code': route,
    'route_variant': variant,
    'direction': direction,
    'day_type': day,
    'service_type': service,
    'departure_time': time,
  };
}

void main() {
  group('Km18ScheduleMapper', () {
    test('maps outbound university departures', () {
      final routes = Km18ScheduleMapper.map([record()]);

      expect(routes.length, 1);
      expect(routes.first.name, 'KM18');
      expect(routes.first.origin, 'Sabanci University');
      expect(routes.first.destination, 'Kurtkoy Mahallesi Metro');
      expect(routes.first.dayType, 'Weekday');
      expect(routes.first.transportType, 'Bus');
    });

    test('maps inbound university departures', () {
      final routes = Km18ScheduleMapper.map([
        record(variant: 'KM18_D_D0', direction: 'D'),
      ]);

      expect(routes.length, 1);
      expect(routes.first.origin, 'Kurtkoy Mahallesi Metro');
      expect(routes.first.destination, 'Sabanci University');
    });

    test('separates weekday Saturday and Sunday', () {
      final routes = Km18ScheduleMapper.map([
        record(day: 'H'),
        record(day: 'C'),
        record(day: 'P'),
      ]);

      expect(routes.length, 3);
      expect(routes.map((r) => r.dayType), ['Weekday', 'Saturday', 'Sunday']);
    });

    test('sorts times and removes duplicates', () {
      final routes = Km18ScheduleMapper.map([
        record(time: '10:00'),
        record(time: '07:00'),
        record(time: '08:00'),
        record(time: '07:00'),
      ]);

      expect(routes.first.departureTimes, ['07:00', '08:00', '10:00']);
    });

    test('excludes non-campus route variants', () {
      final routes = Km18ScheduleMapper.map([record(variant: 'KM18_G_D4663')]);

      expect(routes, isEmpty);
    });

    test('excludes rest records and unrelated bus routes', () {
      final routes = Km18ScheduleMapper.map([
        record(service: 'Ara Dinlen'),
        record(route: '500T'),
      ]);

      expect(routes, isEmpty);
    });

    test('ignores invalid times and unknown day codes', () {
      final routes = Km18ScheduleMapper.map([
        record(time: '25:00'),
        record(time: '08:99'),
        record(time: 'invalid'),
        record(day: 'X'),
        <String, dynamic>{},
      ]);

      expect(routes, isEmpty);
    });

    test('does not invent fare information', () {
      final routes = Km18ScheduleMapper.map([record()]);

      expect(routes.first.studentFare, isNull);
      expect(routes.first.fullFare, isNull);
    });

    test('handles empty API responses', () {
      expect(Km18ScheduleMapper.map([]), isEmpty);
    });
  });
}
