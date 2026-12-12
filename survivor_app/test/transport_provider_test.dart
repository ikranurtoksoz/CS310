import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/models/route.dart';
import 'package:survivor_app/providers/transport_provider.dart';
import 'package:survivor_app/services/transport_repository.dart';

class TestTransportRepository implements TransportRepository {
  final controller = StreamController<List<TransportRoute>>.broadcast();

  @override
  Stream<List<TransportRoute>> watchAll() => controller.stream;
}

void main() {
  late TestTransportRepository repository;
  late TransportProvider provider;

  const route = TransportRoute(
    id: 'km18-test',
    name: 'KM18',
    origin: 'Sabanci University',
    destination: 'Kurtkoy Mahallesi Metro',
    dayType: 'Weekday',
    departureTimes: ['08:00', '09:00'],
    transportType: 'Bus',
  );

  setUp(() {
    repository = TestTransportRepository();
    provider = TransportProvider(repository: repository);
  });

  tearDown(() async {
    provider.dispose();
    await repository.controller.close();
  });

  test('enters loading state', () async {
    await provider.loadRoutes();

    expect(provider.isLoading, isTrue);
    expect(provider.hasError, isFalse);
  });

  test('loads routes successfully', () async {
    await provider.loadRoutes();

    repository.controller.add([route]);
    await Future<void>.delayed(Duration.zero);

    expect(provider.isLoading, isFalse);
    expect(provider.routes.length, 1);
    expect(provider.routes.first.name, 'KM18');
    expect(provider.hasError, isFalse);
    expect(provider.isEmpty, isFalse);
  });

  test('handles empty schedules', () async {
    await provider.loadRoutes();

    repository.controller.add([]);
    await Future<void>.delayed(Duration.zero);

    expect(provider.isLoading, isFalse);
    expect(provider.isEmpty, isTrue);
    expect(provider.hasError, isFalse);
  });

  test('handles repository errors without fake data', () async {
    await provider.loadRoutes();

    repository.controller.addError(Exception('Network error'));
    await Future<void>.delayed(Duration.zero);

    expect(provider.isLoading, isFalse);
    expect(provider.hasError, isTrue);
    expect(provider.routes, isEmpty);
  });

  test('refreshes successfully after an error', () async {
    await provider.loadRoutes();

    repository.controller.addError(Exception('Network error'));
    await Future<void>.delayed(Duration.zero);

    expect(provider.hasError, isTrue);

    await provider.refresh();

    expect(provider.isLoading, isTrue);
    expect(provider.hasError, isFalse);

    repository.controller.add([route]);
    await Future<void>.delayed(Duration.zero);

    expect(provider.routes.length, 1);
    expect(provider.isLoading, isFalse);
    expect(provider.hasError, isFalse);
  });

  test('receives updated schedules from repository', () async {
    await provider.loadRoutes();

    repository.controller.add([route]);
    await Future<void>.delayed(Duration.zero);

    expect(provider.routes.length, 1);

    repository.controller.add([]);
    await Future<void>.delayed(Duration.zero);

    expect(provider.routes, isEmpty);
    expect(provider.isEmpty, isTrue);
  });
}
