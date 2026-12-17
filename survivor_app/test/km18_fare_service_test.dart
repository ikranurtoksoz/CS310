import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/services/km18_fare_service.dart';

void main() {
  late FakeFirebaseFirestore db;
  late Km18FareService service;

  setUp(() {
    db = FakeFirebaseFirestore();
    service = Km18FareService(firestore: db);
  });

  test('reads verified KM18 fares', () async {
    await db.collection('routes').doc('km18').set({
      'studentFare': 22.55,
      'fullFare': 46.20,
    });

    final fares = await service.fetchFares();

    expect(fares.student, 22.55);
    expect(fares.full, 46.20);
  });

  test('handles missing document', () async {
    final fares = await service.fetchFares();

    expect(fares.student, isNull);
    expect(fares.full, isNull);
  });

  test('accepts numeric strings', () async {
    await db.collection('routes').doc('km18').set({
      'studentFare': '22.55',
      'fullFare': '46.20',
    });

    final fares = await service.fetchFares();

    expect(fares.student, 22.55);
    expect(fares.full, 46.20);
  });

  test('handles missing individual fare', () async {
    await db.collection('routes').doc('km18').set({'studentFare': 22.55});

    final fares = await service.fetchFares();

    expect(fares.student, 22.55);
    expect(fares.full, isNull);
  });

  test('rejects invalid and negative fares', () async {
    await db.collection('routes').doc('km18').set({
      'studentFare': 'invalid',
      'fullFare': -10,
    });

    final fares = await service.fetchFares();

    expect(fares.student, isNull);
    expect(fares.full, isNull);
  });

  test('rejects non-finite fares', () {
    expect(Km18FareService.parseFare(double.nan), isNull);
    expect(Km18FareService.parseFare(double.infinity), isNull);
  });
}
