import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:survivor_app/services/favorite_service.dart';
import 'package:survivor_app/services/route_favorites_repository.dart';

void main() {
  late FakeFirebaseFirestore db;
  late RouteFavoritesRepository repository;

  const userA = 'user-a';
  const userB = 'user-b';
  const km18 = 'Bus|KM18';
  const shuttle = 'Shuttle|Kadikoy Shuttle';

  Future<void> bind(String uid) async {
    await FavoriteService.bindUser(uid, repository: repository);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  setUp(() async {
    await FavoriteService.unbindUser();
    SharedPreferences.setMockInitialValues({});

    db = FakeFirebaseFirestore();
    repository = RouteFavoritesRepository(firestore: db);

    for (final uid in [userA, userB]) {
      await db.collection('users').doc(uid).set({
        'name': uid,
        'role': 'user',
        'favourites': {
          'routes': <String>[],
          'meals': ['meal-1'],
        },
      });
    }
  });

  tearDown(() async {
    await FavoriteService.unbindUser();
  });

  test('binds authenticated user', () async {
    await bind(userA);

    expect(FavoriteService.currentUid, userA);
  });

  test('loads cloud favorites', () async {
    await repository.addFavorite(userA, km18);
    await bind(userA);

    expect(FavoriteService.isFavorite(km18), isTrue);
  });

  test('writes favorites to Firestore', () async {
    await bind(userA);
    await FavoriteService.addFavorite(km18);

    expect(
      await repository
          .watchFavorites(userA)
          .firstWhere((routes) => routes.contains(km18))
          .timeout(const Duration(seconds: 2)),
      {km18},
    );
  });

  test('removes favorites from Firestore', () async {
    await bind(userA);
    await FavoriteService.addFavorite(km18);
    await repository
        .watchFavorites(userA)
        .firstWhere((routes) => routes.contains(km18))
        .timeout(const Duration(seconds: 2));
    await FavoriteService.removeFavorite(km18);

    expect(
      await repository
          .watchFavorites(userA)
          .firstWhere((routes) => routes.isEmpty)
          .timeout(const Duration(seconds: 2)),
      isEmpty,
    );
  });

  test('stores favorites under user-specific local key', () async {
    await bind(userA);
    await FavoriteService.addFavorite(km18);

    final prefs = await SharedPreferences.getInstance();

    expect(prefs.getStringList(FavoriteService.storageKeyFor(userA)), [km18]);
  });

  test('isolates favorites when switching accounts', () async {
    await repository.addFavorite(userA, km18);
    await repository.addFavorite(userB, shuttle);

    await bind(userA);
    expect(FavoriteService.favorites.value, {km18});

    await bind(userB);
    expect(FavoriteService.favorites.value, {shuttle});
  });

  test('clears visible favorites on logout', () async {
    await bind(userA);
    await FavoriteService.addFavorite(km18);

    await FavoriteService.unbindUser();

    expect(FavoriteService.currentUid, isNull);
    expect(FavoriteService.favorites.value, isEmpty);
  });

  test('restores cloud favorites after login again', () async {
    await bind(userA);
    await FavoriteService.addFavorite(km18);

    await FavoriteService.unbindUser();
    await bind(userA);

    expect(FavoriteService.isFavorite(km18), isTrue);
  });

  test('preserves meal favorites', () async {
    await bind(userA);
    await FavoriteService.addFavorite(km18);

    final snapshot = await db.collection('users').doc(userA).get();

    expect(snapshot.data()!['favourites']['meals'], ['meal-1']);
  });

  test('does not migrate anonymous favorites into account', () async {
    await FavoriteService.addFavorite(km18);
    await bind(userB);

    expect(FavoriteService.favorites.value, isEmpty);
    expect(await repository.watchFavorites(userB).first, isEmpty);
  });

  test('receives remote favorite changes', () async {
    await bind(userA);

    await repository.addFavorite(userA, shuttle);

    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(FavoriteService.isFavorite(shuttle), isTrue);
  });

  test('ignores old account updates after switching', () async {
    await bind(userA);
    await bind(userB);

    await repository.addFavorite(userA, km18);

    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(FavoriteService.currentUid, userB);
    expect(FavoriteService.favorites.value, isEmpty);
  });
}
