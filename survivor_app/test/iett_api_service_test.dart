import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:survivor_app/services/iett_api_service.dart';

void main() {
  group('IettApiService', () {
    test('Fetches KM18 schedule successfully', () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/v1/routes/KM18/schedule');

        return http.Response('''
          [
            {
              "route_code": "KM18",
              "direction": "G",
              "day_type": "H",
              "service_type": "Normal",
              "departure_time": "07:20"
            }
          ]
          ''', 200);
      });

      final service = IettApiService(client: client);
      addTearDown(service.dispose);

      final result = await service.fetchKm18Schedule();

      expect(result.length, 1);
      expect(result.first['route_code'], 'KM18');
      expect(result.first['departure_time'], '07:20');
    });

    test('Handles an empty schedule', () async {
      final client = MockClient((request) async {
        return http.Response('[]', 200);
      });

      final service = IettApiService(client: client);
      addTearDown(service.dispose);

      final result = await service.fetchKm18Schedule();

      expect(result, isEmpty);
    });

    test('Throws an exception on HTTP error', () async {
      final client = MockClient((request) async {
        return http.Response('Server error', 500);
      });

      final service = IettApiService(client: client);
      addTearDown(service.dispose);

      await expectLater(service.fetchKm18Schedule(), throwsA(isA<Exception>()));
    });

    test('Rejects an invalid JSON structure', () async {
      final client = MockClient((request) async {
        return http.Response('{"error": "Invalid data"}', 200);
      });

      final service = IettApiService(client: client);
      addTearDown(service.dispose);

      await expectLater(
        service.fetchKm18Schedule(),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
