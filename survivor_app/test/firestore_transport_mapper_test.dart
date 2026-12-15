import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/services/firestore_transport_mapper.dart';

Map<String, dynamic> document(Map<String, dynamic> departures) {
  return {
    'name': 'Kadikoy Shuttle',
    'type': 'Shuttle',
    'origin': 'Sabanci University',
    'destination': 'Kadikoy',
    'studentFare': null,
    'fullFare': null,
    'departures': departures,
  };
}

void main() {
  test('maps outbound departures', () {
    final routes = FirestoreTransportMapper.map(
      'shuttle-6',
      document({
        'weekday': {
          'out': ['13:45', '17:45'],
        },
      }),
    );

    final route = routes.single;

    expect(route.id, 'shuttle-6-weekday-out');
    expect(route.name, 'Kadikoy Shuttle');
    expect(route.transportType, 'Shuttle');
    expect(route.origin, 'Sabanci University');
    expect(route.destination, 'Kadikoy');
    expect(route.dayType, 'Weekday');
    expect(route.departureTimes, ['13:45', '17:45']);
  });

  test('reverses locations for inbound departures', () {
    final route = FirestoreTransportMapper.map(
      'shuttle-6',
      document({
        'weekday': {
          'back': ['07:00', '09:00'],
        },
      }),
    ).single;

    expect(route.id, 'shuttle-6-weekday-back');
    expect(route.origin, 'Kadikoy');
    expect(route.destination, 'Sabanci University');
  });

  test('maps all six day and direction combinations', () {
    final routes = FirestoreTransportMapper.map(
      'shuttle-6',
      document({
        'weekday': {
          'out': ['08:00'],
          'back': ['09:00'],
        },
        'saturday': {
          'out': ['10:00'],
          'back': ['11:00'],
        },
        'sunday': {
          'out': ['12:00'],
          'back': ['13:00'],
        },
      }),
    );

    expect(routes.length, 6);
    expect(routes.map((r) => r.id).toSet().length, 6);

    expect(routes.map((r) => r.dayType).toSet(), {
      'Weekday',
      'Saturday',
      'Sunday',
    });
  });

  test('supports legacy weekend schedules', () {
    final routes = FirestoreTransportMapper.map(
      'shuttle-6',
      document({
        'weekend': {
          'out': ['10:00'],
        },
      }),
    );

    expect(routes.length, 2);

    expect(routes.map((r) => r.dayType), containsAll(['Saturday', 'Sunday']));
  });

  test('explicit day overrides legacy weekend', () {
    final routes = FirestoreTransportMapper.map(
      'shuttle-6',
      document({
        'weekend': {
          'out': ['10:00'],
        },
        'saturday': {
          'out': ['12:00'],
        },
      }),
    );

    expect(routes.firstWhere((r) => r.dayType == 'Saturday').departureTimes, [
      '12:00',
    ]);

    expect(routes.firstWhere((r) => r.dayType == 'Sunday').departureTimes, [
      '10:00',
    ]);
  });

  test('does not replace explicitly empty schedules', () {
    final routes = FirestoreTransportMapper.map(
      'shuttle-6',
      document({
        'weekend': {
          'out': ['10:00'],
        },
        'saturday': {'out': [], 'back': []},
      }),
    );

    expect(routes.length, 1);
    expect(routes.single.dayType, 'Sunday');
  });

  test('sorts departures and removes duplicates', () {
    final route = FirestoreTransportMapper.map(
      'shuttle-6',
      document({
        'weekday': {
          'out': ['19:00', '08:00', '08:00'],
        },
      }),
    ).single;

    expect(route.departureTimes, ['08:00', '19:00']);
  });

  test('filters invalid departure values', () {
    final route = FirestoreTransportMapper.map(
      'shuttle-6',
      document({
        'weekday': {
          'out': ['25:00', '09:70', null, 123, '08:00'],
        },
      }),
    ).single;

    expect(route.departureTimes, ['08:00']);
  });

  test('preserves unknown fares as null', () {
    final route = FirestoreTransportMapper.map(
      'shuttle-6',
      document({
        'weekday': {
          'out': ['08:00'],
        },
      }),
    ).single;

    expect(route.studentFare, isNull);
    expect(route.fullFare, isNull);
  });

  test('converts numeric and string fares', () {
    final data = document({
      'weekday': {
        'out': ['08:00'],
      },
    });

    data['studentFare'] = 45;
    data['fullFare'] = '60.50';

    final route = FirestoreTransportMapper.map('shuttle-6', data).single;

    expect(route.studentFare, 45.0);
    expect(route.fullFare, 60.5);
  });

  test('returns empty list for empty schedules', () {
    final routes = FirestoreTransportMapper.map('shuttle-6', document({}));

    expect(routes, isEmpty);
  });

  test('rejects malformed Firestore documents', () {
    expect(
      () => FirestoreTransportMapper.map('invalid-route', {'name': 'Invalid'}),
      throwsA(isA<FormatException>()),
    );
  });

  test('also supports KM18 bus documents', () {
    final data = document({
      'weekday': {
        'out': ['08:00'],
      },
    });

    data['name'] = 'KM18';
    data['type'] = 'Bus';
    data['destination'] = 'Kurtkoy Mahallesi Metro';

    final route = FirestoreTransportMapper.map('km18', data).single;

    expect(route.name, 'KM18');
    expect(route.transportType, 'Bus');
    expect(route.destination, 'Kurtkoy Mahallesi Metro');
  });
}
