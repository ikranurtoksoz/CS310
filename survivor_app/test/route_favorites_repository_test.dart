import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/services/route_favorites_repository.dart';

void main() {
  late FakeFirebaseFirestore db;
  late RouteFavoritesRepository repository;

  const uid = 'user-a';
  const km18 = 'Bus|KM18';
  const shuttle = 'Shuttle|Kadikoy Shuttle';

  setUp(() async {
    db = FakeFirebaseFirestore();
    repository = RouteFavoritesRepository(firestore: db);

    await db.collection('users').doc(uid).set({
      'name': 'Test User',
      'role': 'user',
      'favourites': {
        'routes': <String>[],
        'meals': ['meal-1'],
      },
    });
  });

  test('loads empty route favorites', () async {
    expect(await repository.watchFavorites(uid).first, isEmpty);
  });

  test('adds a route favorite', () async {
    await repository.addFavorite(uid, km18);

    expect(await repository.watchFavorites(uid).first, {km18});
  });

  test('removes a route favorite', () async {
    await repository.addFavorite(uid, km18);
    await repository.removeFavorite(uid, km18);

    expect(await repository.watchFavorites(uid).first, isEmpty);
  });

  test('does not create duplicate favorites', () async {
    await repository.addFavorite(uid, km18);
    await repository.addFavorite(uid, km18);

    expect(await repository.watchFavorites(uid).first, {km18});
  });

  test('preserves meal favorites and profile fields', () async {
    await repository.addFavorite(uid, km18);
    await repository.removeFavorite(uid, km18);

    final snapshot = await db.collection('users').doc(uid).get();
    final data = snapshot.data()!;

    expect(data['favourites']['meals'], ['meal-1']);
    expect(data['name'], 'Test User');
    expect(data['role'], 'user');
  });

  test('keeps different users favorites separate', () async {
    await db.collection('users').doc('user-b').set({
      'favourites': {
        'routes': [shuttle],
      },
    });

    await repository.addFavorite(uid, km18);

    expect(await repository.watchFavorites(uid).first, {km18});

    expect(await repository.watchFavorites('user-b').first, {shuttle});
  });

  test('supports users without existing favourites field', () async {
    await db.collection('users').doc('user-c').set({
      'name': 'New User',
      'role': 'user',
    });

    await repository.addFavorite('user-c', km18);

    expect(await repository.watchFavorites('user-c').first, {km18});
  });

  test('supports concurrent favorite additions', () async {
    await Future.wait([
      repository.addFavorite(uid, km18),
      repository.addFavorite(uid, shuttle),
    ]);

    expect(await repository.watchFavorites(uid).first, {km18, shuttle});
  });

  test('streams favorite changes', () async {
    final assertion = expectLater(
      repository.watchFavorites(uid),
      emitsInOrder([
        isEmpty,
        {km18},
      ]),
    );

    await Future<void>.delayed(Duration.zero);
    await repository.addFavorite(uid, km18);

    await assertion;
  });
}
