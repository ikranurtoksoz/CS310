import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FavoriteService {
  FavoriteService._();

  static const String storageKey = 'favourites.routes.v1';

  static final ValueNotifier<Set<String>> favorites = ValueNotifier(<String>{});

  static Future<void>? _loading;
  static Future<void> _pendingWrite = Future<void>.value();

  static Future<void> ensureLoaded() {
    return _loading ??= _load();
  }

  static Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(storageKey) ?? [];

      favorites.value = Set<String>.unmodifiable(saved);
    } catch (error) {
      debugPrint('FavoriteService: load failed: $error');
      rethrow;
    }
  }

  static bool isFavorite(String routeKey) => favorites.value.contains(routeKey);

  static Future<void> toggleFavorite(String routeKey) {
    return _enqueue(() async {
      await ensureLoaded();

      final updated = Set<String>.from(favorites.value);

      if (!updated.add(routeKey)) {
        updated.remove(routeKey);
      }

      await _save(updated);
    });
  }

  static Future<void> addFavorite(String routeKey) {
    return _enqueue(() async {
      await ensureLoaded();

      final updated = Set<String>.from(favorites.value)..add(routeKey);

      await _save(updated);
    });
  }

  static Future<void> removeFavorite(String routeKey) {
    return _enqueue(() async {
      await ensureLoaded();

      final updated = Set<String>.from(favorites.value)..remove(routeKey);

      await _save(updated);
    });
  }

  static Future<void> _enqueue(Future<void> Function() operation) {
    final result = _pendingWrite.then((_) => operation());

    _pendingWrite = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('FavoriteService: save failed: $error');
      },
    );

    return result;
  }

  static Future<void> _save(Set<String> updated) async {
    final prefs = await SharedPreferences.getInstance();
    final values = updated.toList()..sort();

    final success = await prefs.setStringList(storageKey, values);

    if (!success) {
      throw StateError('Could not save route favorites.');
    }

    favorites.value = Set<String>.unmodifiable(updated);
  }

  static List<String> getFavoriteRouteIds() => favorites.value.toList();

  @visibleForTesting
  static void resetForTest() {
    favorites.value = <String>{};
    _loading = null;
    _pendingWrite = Future<void>.value();
  }
}
