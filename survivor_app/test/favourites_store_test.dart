import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survivor_app/models/favourite_item.dart';
import 'package:survivor_app/models/meal.dart';
import 'package:survivor_app/services/favourites_store.dart';

const _soup = Meal(
  id: 'soup',
  name: 'Mercimek',
  category: 'Çorba',
  location: DiningLocation.yemekhane,
);

const _route = FavouriteItem(
  id: 'route:km18',
  kind: FavouriteKind.route,
  title: 'KM18',
  subtitle: 'Sabancı → Kartal',
);

/// Lets the store's unawaited save finish.
Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<List<dynamic>> _saved() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(FavouritesStore.storageKey);
  return raw == null ? [] : jsonDecode(raw) as List<dynamic>;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final store = FavouritesStore.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store.resetForTest();
  });

  test('add ignores duplicates and remove deletes by id', () async {
    store.add(_route);
    store.add(_route);
    expect(store.all, hasLength(1));
    expect(store.routes.single.id, 'route:km18');

    store.remove('route:km18');
    expect(store.all, isEmpty);
    await _settle();
  });

  test('toggleMeal adds then removes a meal and reports the result', () async {
    expect(store.toggleMeal(_soup), isTrue);
    expect(store.isMealFavourite(_soup), isTrue);
    expect(store.meals.single.id, FavouritesStore.mealId(_soup));
    expect(store.meals.single.title, 'Mercimek · Yemekhane');
    expect(store.meals.single.category, 'Çorba');

    expect(store.toggleMeal(_soup), isFalse);
    expect(store.isMealFavourite(_soup), isFalse);
    await _settle();
  });

  test('notifies listeners on every change', () async {
    var calls = 0;
    void listener() => calls++;
    store.addListener(listener);
    store.toggleMeal(_soup);
    store.toggleMeal(_soup);
    store.removeListener(listener);
    expect(calls, 2);
    await _settle();
  });

  test('saves meal favourites only, then restores them', () async {
    store.toggleMeal(_soup);
    store.add(_route);
    await _settle();

    final saved = await _saved();
    expect(saved, hasLength(1));
    expect(saved.single['id'], 'meal:soup');

    // Simulate an app restart.
    store.resetForTest();
    expect(store.all, isEmpty);
    await store.ensureLoaded();

    final restored = store.meals.single;
    expect(restored.id, 'meal:soup');
    expect(restored.kind, FavouriteKind.meal);
    expect(restored.title, 'Mercimek · Yemekhane');
    expect(restored.category, 'Çorba');
    expect(store.routes, isEmpty);
  });

  test('removing a meal is persisted', () async {
    store.toggleMeal(_soup);
    await _settle();
    store.toggleMeal(_soup);
    await _settle();

    expect(await _saved(), isEmpty);
  });

  test('loads favourites from existing preferences', () async {
    final item = FavouriteItem(
      id: 'meal:soup',
      kind: FavouriteKind.meal,
      title: 'Mercimek · Yemekhane',
      subtitle: 'Bugün var!',
      highlight: true,
      category: 'Çorba',
    );
    SharedPreferences.setMockInitialValues({
      FavouritesStore.storageKey: jsonEncode([item.toJson()]),
    });

    await store.ensureLoaded();
    expect(store.isMealFavourite(_soup), isTrue);
    expect(store.meals.single.highlight, isTrue);
  });

  test('a meal added before loading does not overwrite saved ones', () async {
    const pide = Meal(
      id: 'pide',
      name: 'Kıymalı pide',
      category: 'Pide',
      location: DiningLocation.piazza,
    );
    SharedPreferences.setMockInitialValues({
      FavouritesStore.storageKey: jsonEncode([
        const FavouriteItem(
          id: 'meal:soup',
          kind: FavouriteKind.meal,
          title: 'Mercimek · Yemekhane',
          subtitle: 'Bugün var!',
        ).toJson(),
      ]),
    });

    store.toggleMeal(pide);
    await store.ensureLoaded();
    await _settle();

    expect(store.meals.map((m) => m.id),
        containsAll(['meal:soup', 'meal:pide']));
    final ids = (await _saved()).map((e) => e['id']);
    expect(ids, containsAll(['meal:soup', 'meal:pide']));
  });

  test('ignores corrupt saved data', () async {
    SharedPreferences.setMockInitialValues({
      FavouritesStore.storageKey: 'not json',
    });
    await store.ensureLoaded();
    expect(store.all, isEmpty);
  });
}
