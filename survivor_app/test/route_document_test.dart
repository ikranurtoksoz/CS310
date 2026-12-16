import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/models/admin_entry.dart';
import 'package:survivor_app/models/route_document.dart';

RouteDocument _route() => RouteDocument.fromMap('cs', {
  'name': 'Campus Shuttle',
  'type': 'Shuttle',
  'origin': 'Sabanci University',
  'destination': 'Kadikoy',
  'studentFare': 45,
  'fullFare': null,
  'departures': {
    'weekday': {
      'out': ['07:30', '09:30'],
      'back': ['08:30'],
    },
    'saturday': {
      'out': ['10:00'],
    },
  },
})!;

void main() {
  test('parses the schema; missing days/directions become empty', () {
    final r = _route();
    expect(r.studentFare, 45.0);
    expect(r.fullFare, isNull);
    expect(r.departures['weekday']!['out'], ['07:30', '09:30']);
    expect(r.departures['sunday']!['back'], isEmpty);
    expect(r.slots().length, 4);
  });

  test('bad times in the document are dropped, bad documents skipped', () {
    final r = RouteDocument.fromMap('x', {
      'name': 'n',
      'origin': 'a',
      'destination': 'b',
      'departures': {
        'weekday': {
          'out': ['7:30', '25:00', '08:00'],
        },
      },
    })!;
    expect(r.departures['weekday']!['out'], ['08:00']);
    expect(RouteDocument.fromMap('x', {'name': 'n'}), isNull);
  });

  test('add keeps sorted order, ignores duplicates', () {
    var r = _route().withTime(const TimeSlot('cs', 'weekday', 'out', '08:00'));
    expect(r.departures['weekday']!['out'], ['07:30', '08:00', '09:30']);
    r = r.withTime(const TimeSlot('cs', 'weekday', 'out', '08:00'));
    expect(r.departures["weekday"]!["out"]!.length, 3);
  });

  test('add appends when the stored list is not sorted (after midnight)', () {
    final r = RouteDocument.fromMap('x', {
      'name': 'n',
      'origin': 'a',
      'destination': 'b',
      'departures': {
        'weekday': {
          'out': ['22:00', '00:15'],
        },
      },
    })!.withTime(const TimeSlot('x', 'weekday', 'out', '23:00'));
    expect(r.departures['weekday']!['out'], ['22:00', '00:15', '23:00']);
  });

  test('invalid time is rejected; remove works', () {
    expect(
      () => _route().withTime(const TimeSlot('cs', 'sunday', 'out', '9:5')),
      throwsArgumentError,
    );
    final r = _route().withoutTime(
      const TimeSlot('cs', 'weekday', 'back', '08:30'),
    );
    expect(r.departures['weekday']!['back'], isEmpty);
  });

  test('slot id round-trips; menu ids are not slots', () {
    const s = TimeSlot('route|1', 'saturday', 'back', '10:00');
    final p = TimeSlot.tryParse(s.id)!;
    expect(
      [p.routeId, p.day, p.direction, p.time],
      ['route|1', 'saturday', 'back', '10:00'],
    );
    expect(TimeSlot.tryParse('1765890000000'), isNull);
  });

  test('legacy Weekend entries are read as Saturday', () {
    final e = TimetableEntry.fromMap({
      'id': '1',
      'routeName': 'r',
      'origin': 'Sabanci University',
      'destination': 'x',
      'dayType': 'Weekend',
      'time': '10:00',
    })!;
    expect(e.dayType, 'Saturday');
    expect(e.outbound, isTrue);
    expect(e.dayKey, 'saturday');
  });
}
