import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/services/firestore_transport_repository.dart';

Map<String, dynamic> routeDocument({
  String name = 'Kadikoy Shuttle',
  String type = 'Shuttle',
  List<String> times = const ['08:00', '10:00'],
}) {
  return {
    'name': name,
    'type': type,
    'origin': 'Sabanci University',
    'destination': 'Kadikoy',
    'departures': {
      'weekday': {
        'out': times,
        'back': ['12:00'],
      },
    },
  };
}

void main() {
  late FakeFirebaseFirestore firestore;

  setUp(() {
    firestore = FakeFirebaseFirestore();
  });

  test('returns empty list when collection is empty', () async {
    final repository = FirestoreTransportRepository(firestore: firestore);

    expect(await repository.watchAll().first, isEmpty);
  });

  test('reads and maps Firestore route documents', () async {
    await firestore.collection('routes').doc('shuttle-6').set(routeDocument());

    final repository = FirestoreTransportRepository(firestore: firestore);

    final routes = await repository.watchAll().first;

    expect(routes.length, 2);
    expect(routes.first.name, 'Kadikoy Shuttle');
    expect(routes.first.departureTimes, ['08:00', '10:00']);
  });

  test('reads multiple route documents', () async {
    await firestore.collection('routes').doc('shuttle-6').set(routeDocument());

    await firestore
        .collection('routes')
        .doc('shuttle-9')
        .set(routeDocument(name: 'Viaport Shuttle'));

    final repository = FirestoreTransportRepository(firestore: firestore);

    final routes = await repository.watchAll().first;

    expect(routes.length, 4);
    expect(routes.map((route) => route.name).toSet(), {
      'Kadikoy Shuttle',
      'Viaport Shuttle',
    });
  });

  test('filters routes by transport type', () async {
    await firestore.collection('routes').doc('shuttle-6').set(routeDocument());

    await firestore
        .collection('routes')
        .doc('km18')
        .set(routeDocument(name: 'KM18', type: 'Bus'));

    final repository = FirestoreTransportRepository(
      firestore: firestore,
      transportType: 'Shuttle',
    );

    final routes = await repository.watchAll().first;

    expect(routes.length, 2);
    expect(routes.every((route) => route.transportType == 'Shuttle'), isTrue);
  });

  test('emits updated departure times', () async {
    final document = firestore.collection('routes').doc('shuttle-6');

    await document.set(routeDocument());

    final repository = FirestoreTransportRepository(firestore: firestore);

    final expectation = expectLater(
      repository.watchAll(),
      emitsThrough(
        predicate((routes) {
          return routes is List &&
              routes.any((route) => route.departureTimes.contains('15:00'));
        }),
      ),
    );

    await document.set(routeDocument(times: ['15:00']));

    await expectation.timeout(
      const Duration(seconds: 5),
      onTimeout: () => throw StateError('Update not received'),
    );
  });

  test('reports malformed documents as stream errors', () async {
    await firestore.collection('routes').doc('invalid').set({
      'name': 'Invalid',
    });

    final repository = FirestoreTransportRepository(firestore: firestore);

    await expectLater(
      repository.watchAll(),
      emitsError(isA<FormatException>()),
    );
  });
}
