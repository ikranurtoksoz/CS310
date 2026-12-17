import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'route_favorites_repository.dart';

class FavoriteService {
  FavoriteService._();

  static const String storageKey = 'favourites.routes.v1';

  static final ValueNotifier<Set<String>> favorites = ValueNotifier(<String>{});

  static String? _uid;
  static int _generation = 0;

  static RouteFavoritesRepository? _repository;
  static StreamSubscription<Set<String>>? _subscription;

  static Future<void>? _loading;
  static Future<void> _pendingWrite = Future<void>.value();

  static String? get currentUid => _uid;

  static String storageKeyFor(String uid) => '$storageKey.$uid';

  static String get _activeStorageKey =>
      _uid == null ? storageKey : storageKeyFor(_uid!);

  static Future<void> bindUser(
    String uid, {
    RouteFavoritesRepository? repository,
  }) async {
    if (_uid == uid) {
      await ensureLoaded();
      return;
    }

    final generation = ++_generation;

    final previousSubscription = _subscription;
    _subscription = null;

    _uid = uid;
    _repository = repository ?? RouteFavoritesRepository();
    _loading = null;
    _pendingWrite = Future<void>.value();

    favorites.value = <String>{};

    await previousSubscription?.cancel();

    if (generation != _generation) return;

    await ensureLoaded();

    if (generation != _generation) return;

    _subscription = _repository!
        .watchFavorites(uid)
        .listen(
          (routes) {
            if (generation != _generation) return;

            favorites.value = Set<String>.unmodifiable(routes);

            unawaited(
              _cacheRoutes(storageKeyFor(uid), routes).catchError((
                Object error,
              ) {
                debugPrint('FavoriteService: cache failed: $error');
              }),
            );
          },
          onError: (Object error) {
            debugPrint('FavoriteService: sync failed: $error');
          },
        );
  }

  static Future<void> unbindUser() async {
    ++_generation;

    final previousSubscription = _subscription;

    _subscription = null;
    _uid = null;
    _repository = null;
    _loading = null;
    _pendingWrite = Future<void>.value();

    favorites.value = <String>{};

    await previousSubscription?.cancel();
  }

  static Future<void> ensureLoaded() {
    return _loading ??= _load(_generation, _activeStorageKey);
  }

  static Future<void> _load(int generation, String key) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(key) ?? [];

    if (generation != _generation) return;

    favorites.value = Set<String>.unmodifiable(saved);
  }

  static bool isFavorite(String routeKey) => favorites.value.contains(routeKey);

  static Future<void> toggleFavorite(String routeKey) {
    return _change(routeKey);
  }

  static Future<void> addFavorite(String routeKey) {
    return _change(routeKey, add: true);
  }

  static Future<void> removeFavorite(String routeKey) {
    return _change(routeKey, add: false);
  }

  static Future<void> _change(String routeKey, {bool? add}) {
    final generation = _generation;
    final uid = _uid;
    final repository = _repository;
    final key = _activeStorageKey;

    return _enqueue(() async {
      if (generation != _generation) return;

      await ensureLoaded();

      if (generation != _generation) return;

      final shouldAdd = add ?? !isFavorite(routeKey);

      if (uid != null && repository != null) {
        if (shouldAdd) {
          await repository.addFavorite(uid, routeKey);
        } else {
          await repository.removeFavorite(uid, routeKey);
        }
      }

      if (generation != _generation) return;

      final updated = Set<String>.from(favorites.value);

      if (shouldAdd) {
        updated.add(routeKey);
      } else {
        updated.remove(routeKey);
      }

      await _cacheRoutes(key, updated);

      if (generation != _generation) return;

      favorites.value = Set<String>.unmodifiable(updated);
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

  static Future<void> _cacheRoutes(String key, Set<String> routes) async {
    final prefs = await SharedPreferences.getInstance();
    final values = routes.toList()..sort();

    final success = await prefs.setStringList(key, values);

    if (!success) {
      throw StateError('Could not save route favorites.');
    }
  }

  static List<String> getFavoriteRouteIds() => favorites.value.toList();

  @visibleForTesting
  static void resetForTest() {
    unawaited(unbindUser());
  }
}
