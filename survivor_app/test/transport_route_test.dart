import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/models/route.dart';

void main() {
  group('TransportRoute serialization', () {
    test('creates a route from a data map', () {
      final route = TransportRoute.fromMap({
        'id': 'route-1',
        'name': 'Campus Shuttle',
        'origin': 'Sabanci University',
        'destination': 'Kadikoy',
        'dayType': 'Weekday',
        'departureTimes': ['08:30', '10:00'],
        'transportType': 'Shuttle',
        'studentFare': 45,
        'fullFare': 60,
      });

      expect(route.id, 'route-1');
      expect(route.name, 'Campus Shuttle');
      expect(route.departureTimes, ['08:30', '10:00']);
      expect(route.studentFare, 45.0);
      expect(route.fullFare, 60.0);
    });

    test('handles missing and null fields safely', () {
      final route = TransportRoute.fromMap({
        'name': null,
        'departureTimes': null,
        'studentFare': null,
      });

      expect(route.name, '');
      expect(route.departureTimes, isEmpty);
      expect(route.studentFare, isNull);
      expect(route.fullFare, isNull);
    });

    test('uses the Firestore document ID', () {
      final route = TransportRoute.fromMap({
        'id': 'old-id',
      }, documentId: 'firestore-id');

      expect(route.id, 'firestore-id');
    });

    test('converts a route to a map and back', () {
      const original = TransportRoute(
        id: 'route-2',
        name: 'Campus Shuttle',
        origin: 'Sabanci University',
        destination: 'Kadikoy',
        dayType: 'Weekday',
        departureTimes: ['09:30', '12:00'],
        transportType: 'Shuttle',
        studentFare: 45.0,
        fullFare: 60.0,
      );

      final restored = TransportRoute.fromMap(original.toMap());

      expect(restored.toMap(), original.toMap());
      expect(restored.routeKey, original.routeKey);
    });
  });
}
