import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survivor_app/services/firestore_transport_repository.dart';
import 'package:survivor_app/services/iett_api_service.dart';
import 'package:survivor_app/services/transport_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'Loads Firestore KM18 schedule when API and cache are unavailable',
    () async {
      final firestore = FakeFirebaseFirestore();

      await firestore.collection('routes').doc('km18').set({
        'name': 'KM18',
        'type': 'Bus',
        'origin': 'Sabanci University',
        'destination': 'Kurtkoy Mahallesi Metro',
        'departures': {
          'weekday': {
            'out': ['08:00'],
            'back': ['09:00'],
          },
        },
      });

      final service = IettApiService(
        client: MockClient((_) async => http.Response('Forbidden', 403)),
      );

      addTearDown(service.dispose);

      final repository = IettTransportRepository(
        apiService: service,
        fallbackRepository: FirestoreTransportRepository(
          firestore: firestore,
          transportType: 'Bus',
        ),
      );

      final routes = await repository.watchAll().first;

      expect(routes.length, 2);
      expect(routes.first.name, 'KM18');
      expect(routes.first.departureTimes, ['08:00']);
      expect(repository.isFromCache, isTrue);
    },
  );

  test('Reports an error when no fallback data exists', () async {
    final service = IettApiService(
      client: MockClient((_) async => http.Response('Unavailable', 503)),
    );

    addTearDown(service.dispose);

    final repository = IettTransportRepository(
      apiService: service,
      fallbackRepository: MockTransportRepository(routes: []),
    );

    await expectLater(repository.watchAll(), emitsError(isA<Exception>()));
  });
}
