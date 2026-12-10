import 'dart:convert';
import 'dart:io';

import 'package:survivor_app/data/mock_transport_data.dart';

void main() {
  final Map<String, Map<String, dynamic>> routes = {};

  const routeIds = {
    'Campus Shuttle': 'campus-shuttle',
    'Kurtkoy Shuttle': 'kurtkoy-shuttle',
    'Pendik Connection': 'pendik-connection',
    'KM18': 'km18',
  };

  for (final route in mockTransportRoutes) {
    final routeId = routeIds[route.name];

    if (routeId == null) {
      throw StateError('Unknown route: ${route.name}');
    }

    final isOutbound = route.origin == 'Sabanci University';

    final day = route.dayType.toLowerCase();
    final direction = isOutbound ? 'out' : 'back';

    final document = routes.putIfAbsent(
      routeId,
      () => {
        'name': route.name,
        'type': route.transportType,
        'origin': isOutbound ? route.origin : route.destination,
        'destination': isOutbound ? route.destination : route.origin,
        'studentFare': route.studentFare,
        'fullFare': route.fullFare,
        'departures': <String, dynamic>{
          'weekday': <String, dynamic>{'out': <String>[], 'back': <String>[]},
          'weekend': <String, dynamic>{'out': <String>[], 'back': <String>[]},
        },
      },
    );

    final departures = document['departures'] as Map<String, dynamic>;

    final dayDepartures = departures[day] as Map<String, dynamic>;

    dayDepartures[direction] = route.departureTimes;
  }

  final output = File('tools/transport_seed.json');

  output.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(routes));

  stdout.writeln('Generated ${routes.length} transport route documents.');

  stdout.writeln('Output: ${output.path}');
}
