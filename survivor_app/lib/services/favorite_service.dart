import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'route_favorites_repository.dart';

class FavoriteService {
  FavoriteService._();

  static const String storageKey = 'favourites.routes.v1';

  static final ValueNotifier<Set<String>> favorites = ValueNotifier(<String>{});

  static final ValueNotifier<String?> syncError = ValueNotifier(null);

  static String? _uid;
  static int _generation = 0;
  static int _nextToken = 0;

  static RouteFavoritesRepository? _repository;
  static StreamSubscription<Set<String>>? _subscription;

  static Future<void>? _loading;
  static Future<void> _pendingWrite = Future<void>.value();

  static final Map<String, ({int token, bool add})> _pendingChanges = {};

  static bool get hasPendingSync => _pendingChanges.isNotEmpty;

  static String? get currentUid => _uid;

  static String storageKeyFor(String uid) => '$storageKey.$uid';

  static String get _activeStorageKey =>
      _uid == null ? storageKey : storageKeyFor(_uid!);

  static Set<String> _applyPending(Set<String> routes) {
    final result = Set<String>.from(routes);

    for (final entry in _pendingChanges.entries) {
      if (entry.value.add) {
        result.add(entry.key);
      } else {
        result.remove(entry.key);
      }
    }

    return result;
  }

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
    _pendingChanges.clear();

    favorites.value = <String>{};
    syncError.value = null;

    await previousSubscription?.cancel();

    if (generation != _generation) return;

    await ensureLoaded();

    if (generation != _generation) return;

    _subscription = _repository!
        .watchFavorites(uid)
        .listen(
          (routes) {
            if (generation != _generation) return;

            final visible = _applyPending(routes);
            favorites.value = Set<String>.unmodifiable(visible);

            unawaited(
              _cacheRoutes(storageKeyFor(uid), visible).catchError((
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
    _pendingChanges.clear();

    favorites.value = <String>{};
    syncError.value = null;

    await previousSubscription?.cancel();
  }

  static Future<void> ensureLoaded() {
    return _loading ??= _load(_generation, _activeStorageKey);
  }

  static Future<void> _load(int generation, String key) async {
    List<String> saved = [];

    try {
      final prefs = await SharedPreferences.getInstance();
      saved = prefs.getStringList(key) ?? [];
    } catch (_) {
      // Missing or invalid local data falls back to an empty list.
    }

    if (generation != _generation) return;

    favorites.value = Set<String>.unmodifiable(saved);
  }

  static bool isFavorite(String routeKey) => favorites.value.contains(routeKey);

  static Future<void> toggleFavorite(String routeKey) => _change(routeKey);

  static Future<void> addFavorite(String routeKey) =>
      _change(routeKey, add: true);

  static Future<void> removeFavorite(String routeKey) =>
      _change(routeKey, add: false);

  static Future<void> _change(String routeKey, {bool? add}) {
    final generation = _generation;
    final uid = _uid;
    final repository = _repository;
    final key = _activeStorageKey;

    return _enqueue(() async {
      if (generation != _generation) return;

      await ensureLoaded();

      if (generation != _generation) return;

      final wasFavorite = isFavorite(routeKey);
      final shouldAdd = add ?? !wasFavorite;

      if (shouldAdd == wasFavorite) return;

      final updated = Set<String>.from(favorites.value);

      if (shouldAdd) {
        updated.add(routeKey);
      } else {
        updated.remove(routeKey);
      }

      final token = ++_nextToken;

      if (uid != null && repository != null) {
        _pendingChanges[routeKey] = (token: token, add: shouldAdd);
      }

      try {
        await _cacheRoutes(key, updated);
      } catch (_) {
        if (generation == _generation &&
            _pendingChanges[routeKey]?.token == token) {
          _pendingChanges.remove(routeKey);
        }
        rethrow;
      }

      if (generation != _generation) return;

      favorites.value = Set<String>.unmodifiable(
        uid == null ? updated : _applyPending(favorites.value),
      );

      syncError.value = null;

      if (uid != null && repository != null) {
        unawaited(
          _syncRemote(
            repository,
            uid,
            routeKey,
            key,
            token,
            generation,
            shouldAdd,
            wasFavorite,
          ),
        );
      }
    });
  }

  static Future<void> _syncRemote(
    RouteFavoritesRepository repository,
    String uid,
    String routeKey,
    String key,
    int token,
    int generation,
    bool shouldAdd,
    bool wasFavorite,
  ) async {
    try {
      if (shouldAdd) {
        await repository.addFavorite(uid, routeKey);
      } else {
        await repository.removeFavorite(uid, routeKey);
      }

      if (generation == _generation &&
          _pendingChanges[routeKey]?.token == token) {
        _pendingChanges.remove(routeKey);
      }
    } catch (_) {
      if (generation != _generation ||
          _pendingChanges[routeKey]?.token != token) {
        return;
      }

      _pendingChanges.remove(routeKey);

      final restored = Set<String>.from(favorites.value);

      if (wasFavorite) {
        restored.add(routeKey);
      } else {
        restored.remove(routeKey);
      }

      final visible = _applyPending(restored);
      favorites.value = Set<String>.unmodifiable(visible);

      syncError.value = 'Could not sync route favorite.';

      try {
        await _cacheRoutes(key, visible);
      } catch (_) {
        // Keep the visible state even if local storage fails.
      }
    }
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
