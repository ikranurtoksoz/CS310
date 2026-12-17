import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/models/route.dart';
import 'package:survivor_app/utils/transport_fare.dart';

TransportRoute makeRoute({String type = 'Bus', double? student, double? full}) {
  return TransportRoute(
    id: 'test-route',
    name: 'Test Route',
    origin: 'Campus',
    destination: 'Destination',
    dayType: 'Weekday',
    departureTimes: ['08:00'],
    transportType: type,
    studentFare: student,
    fullFare: full,
  );
}

void main() {
  test('KM18 uses student and full fare labels', () {
    expect(
      formatTransportFare(makeRoute(student: 22.55, full: 46.20)),
      'Student: 22.55 TL | Full: 46.20 TL',
    );
  });

  test('shuttle uses SUCard and ticket labels', () {
    expect(
      formatTransportFare(makeRoute(type: 'Shuttle', student: 300, full: 370)),
      'SUCard: 300.00 TL | Ticket: 370.00 TL',
    );
  });

  test('preserves decimal precision', () {
    expect(
      formatTransportFare(makeRoute(student: 22.55, full: 46.2)),
      'Student: 22.55 TL | Full: 46.20 TL',
    );
  });

  test('handles missing fares', () {
    expect(formatTransportFare(makeRoute()), 'Student: N/A | Full: N/A');
  });

  test('displays available fare independently', () {
    expect(
      formatTransportFare(makeRoute(student: 22.55)),
      'Student: 22.55 TL | Full: N/A',
    );
  });

  test('does not display invalid fares', () {
    expect(
      formatTransportFare(makeRoute(student: -10, full: double.nan)),
      'Student: N/A | Full: N/A',
    );
  });
}
