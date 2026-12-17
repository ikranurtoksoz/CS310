import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survivor_app/services/favorite_service.dart';

void main() {
  const km18 = 'Bus|KM18';
  const shuttle = 'Shuttle|Campus Shuttle';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FavoriteService.resetForTest();
  });

  test('starts with empty favorites', () async {
    await FavoriteService.ensureLoaded();

    expect(FavoriteService.favorites.value, isEmpty);
  });

  test('adds a route to favorites', () async {
    await FavoriteService.toggleFavorite(km18);

    expect(FavoriteService.isFavorite(km18), isTrue);
  });

  test('removes a favorite route', () async {
    await FavoriteService.toggleFavorite(km18);
    await FavoriteService.toggleFavorite(km18);

    expect(FavoriteService.isFavorite(km18), isFalse);
  });

  test('persists favorites in SharedPreferences', () async {
    await FavoriteService.addFavorite(km18);

    final prefs = await SharedPreferences.getInstance();

    expect(prefs.getStringList(FavoriteService.storageKey), [km18]);
  });

  test('restores favorites after service restart', () async {
    await FavoriteService.addFavorite(km18);

    FavoriteService.resetForTest();
    await FavoriteService.ensureLoaded();

    expect(FavoriteService.isFavorite(km18), isTrue);
  });

  test('does not create duplicate favorites', () async {
    await FavoriteService.addFavorite(km18);
    await FavoriteService.addFavorite(km18);

    expect(FavoriteService.favorites.value.length, 1);
  });

  test('supports multiple favorite routes', () async {
    await FavoriteService.addFavorite(km18);
    await FavoriteService.addFavorite(shuttle);

    expect(FavoriteService.favorites.value.length, 2);
  });

  test('persists removal after service restart', () async {
    await FavoriteService.addFavorite(km18);
    await FavoriteService.removeFavorite(km18);

    FavoriteService.resetForTest();
    await FavoriteService.ensureLoaded();

    expect(FavoriteService.isFavorite(km18), isFalse);
  });

  test('does not overwrite saved meal favorites', () async {
    SharedPreferences.setMockInitialValues({'favourites.meals.v1': '[]'});

    await FavoriteService.addFavorite(km18);

    final prefs = await SharedPreferences.getInstance();

    expect(prefs.getString('favourites.meals.v1'), '[]');
  });

  test('handles concurrent favorite operations', () async {
    await Future.wait([
      FavoriteService.addFavorite(km18),
      FavoriteService.addFavorite(shuttle),
    ]);

    expect(FavoriteService.favorites.value, containsAll([km18, shuttle]));
  });
}
