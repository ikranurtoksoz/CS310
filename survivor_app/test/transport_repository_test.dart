import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:survivor_app/services/iett_api_service.dart';
import 'package:survivor_app/services/transport_repository.dart';

void main() {
  group('IettTransportRepository', () {
    test('returns mapped campus routes from API', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode([
            {
              'route_code': 'KM18',
              'route_variant': 'KM18_G_D0',
              'direction': 'G',
              'day_type': 'H',
              'service_type': 'Normal',
              'departure_time': '08:00',
            },
            {
              'route_code': 'KM18',
              'route_variant': 'KM18_D_D0',
              'direction': 'D',
              'day_type': 'H',
              'service_type': 'Normal',
              'departure_time': '09:00',
            },
          ]),
          200,
        );
      });

      final service = IettApiService(client: client);
      addTearDown(service.dispose);

      final repository = IettTransportRepository(apiService: service);

      final routes = await repository.watchAll().first;

      expect(routes.length, 2);
      expect(routes.first.origin, 'Sabanci University');
      expect(routes.first.departureTimes, ['08:00']);
      expect(routes.last.destination, 'Sabanci University');
      expect(routes.last.departureTimes, ['09:00']);
    });

    test('returns empty list when API has no schedules', () async {
      final client = MockClient((request) async {
        return http.Response('[]', 200);
      });

      final service = IettApiService(client: client);
      addTearDown(service.dispose);

      final repository = IettTransportRepository(apiService: service);

      final routes = await repository.watchAll().first;

      expect(routes, isEmpty);
    });

    test('propagates API errors instead of fake data', () async {
      final client = MockClient((request) async {
        return http.Response('Server error', 500);
      });

      final service = IettApiService(client: client);
      addTearDown(service.dispose);

      final repository = IettTransportRepository(apiService: service);

      await expectLater(repository.watchAll(), emitsError(isA<Exception>()));
    });
  });
}
