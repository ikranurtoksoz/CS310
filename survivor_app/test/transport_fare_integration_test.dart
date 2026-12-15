import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:survivor_app/services/iett_api_service.dart';
import 'package:survivor_app/services/km18_fare_service.dart';
import 'package:survivor_app/services/transport_repository.dart';
import 'package:survivor_app/services/firestore_transport_repository.dart';

void main() {
  late FakeFirebaseFirestore db;
  late IettApiService api;
  late IettTransportRepository repository;

  setUp(() {
    db = FakeFirebaseFirestore();

    api = IettApiService(
      client: MockClient((request) async {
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
      }),
    );

    repository = IettTransportRepository(
      apiService: api,
      fareService: Km18FareService(firestore: db),
    );
  });

  tearDown(() {
    repository.dispose();
    api.dispose();
  });

  test('combines API schedules with Firestore fares', () async {
    await db.collection('routes').doc('km18').set({
      'studentFare': 22.55,
      'fullFare': 46.20,
    });

    final routes = await repository.watchAll().first;

    expect(routes.length, 2);

    for (final route in routes) {
      expect(route.studentFare, 22.55);
      expect(route.fullFare, 46.20);
    }

    expect(routes.first.departureTimes, ['08:00']);
    expect(routes.last.departureTimes, ['09:00']);
  });

  test('preserves schedules when fares are missing', () async {
    final routes = await repository.watchAll().first;

    expect(routes.length, 2);
    expect(routes.first.studentFare, isNull);
    expect(routes.first.fullFare, isNull);
    expect(routes.first.departureTimes, ['08:00']);
  });

  test('reads updated fares on refresh', () async {
    final ref = db.collection('routes').doc('km18');

    await ref.set({'studentFare': 22.55, 'fullFare': 46.20});

    final before = await repository.watchAll().first;

    await ref.update({'studentFare': 25.0, 'fullFare': 50.0});

    final after = await repository.watchAll().first;

    expect(before.first.studentFare, 22.55);
    expect(after.first.studentFare, 25.0);
    expect(after.first.fullFare, 50.0);
    expect(after.first.departureTimes, before.first.departureTimes);
  });

  test('Firestore schedule repository skips fare-only KM18 document', () async {
    await db.collection('routes').doc('km18').set({
      'name': 'KM18',
      'type': 'Bus',
      'scheduleSource': 'iett_api',
      'studentFare': 22.55,
      'fullFare': 46.20,
    });

    final firestoreRepository = FirestoreTransportRepository(firestore: db);

    final routes = await firestoreRepository.watchAll().first;

    expect(routes, isEmpty);
  });
}
