import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/favourite_item.dart';
import '../models/meal.dart';

class FavouritesStore extends ChangeNotifier {
  FavouritesStore._();

  static final FavouritesStore instance = FavouritesStore._();

  /// shared_preferences key holding the favourite meal items as JSON.
  static const storageKey = 'favourites.meals.v1';

  final List<FavouriteItem> _items = [];
  Future<void>? _loading;

  List<FavouriteItem> get all => List.unmodifiable(_items);
  List<FavouriteItem> get routes =>
      _items.where((i) => i.kind == FavouriteKind.route).toList();
  List<FavouriteItem> get meals =>
      _items.where((i) => i.kind == FavouriteKind.meal).toList();

  bool contains(String id) => _items.any((i) => i.id == id);

  static String mealId(Meal m) => 'meal:${m.id}';

  bool isMealFavourite(Meal m) => contains(mealId(m));

  /// Loads saved favourite meals once. Safe to call from several screens;
  /// later calls return the same future.
  Future<void> ensureLoaded() => _loading ??= _load();

  void add(FavouriteItem item) {
    if (contains(item.id)) return;
    _items.add(item);
    _changed();
  }

  void remove(String id) {
    _items.removeWhere((i) => i.id == id);
    _changed();
  }

  bool toggleMeal(Meal m) {
    final id = mealId(m);
    if (contains(id)) {
      remove(id);
      return false;
    }
    add(FavouriteItem(
      id: id,
      kind: FavouriteKind.meal,
      title: '${m.name} · ${m.location.label}',
      subtitle: m.servedToday ? 'Bugün var!' : 'Bugün yok',
      highlight: m.servedToday,
      category: m.category,
    ));
    return true;
  }

  /// Clears in-memory state so tests can start from a fresh store.
  @visibleForTesting
  void resetForTest() {
    _items.clear();
    _loading = null;
  }

  void _changed() {
    notifyListeners();
    unawaited(_save());
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null) return;
      final saved = (jsonDecode(raw) as List<dynamic>)
          .map((e) => FavouriteItem.fromJson(e as Map<String, dynamic>))
          .where((i) => i.kind == FavouriteKind.meal && !contains(i.id))
          .toList();
      if (saved.isEmpty) return;
      // Saved items go first; anything added before loading finished stays.
      _items.insertAll(0, saved);
      notifyListeners();
    } catch (e) {
      debugPrint('FavouritesStore: could not load favourites: $e');
    }
  }

  Future<void> _save() async {
    // Never overwrite saved favourites before they have been read.
    await ensureLoaded();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          storageKey, jsonEncode([for (final m in meals) m.toJson()]));
    } catch (e) {
      debugPrint('FavouritesStore: could not save favourites: $e');
    }
  }
}
