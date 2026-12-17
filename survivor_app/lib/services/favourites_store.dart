import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/favourite_item.dart';
import '../models/meal.dart';
import 'auth_repository.dart';

/// Remote copy of a user's favourite meals.
abstract class FavouritesRemote {
  /// Signed-in user id, emitted on every auth change (null when signed out).
  Stream<String?> get userIdChanges;

  Future<List<FavouriteItem>> fetch(String uid);

  Future<void> put(String uid, FavouriteItem item);

  Future<void> delete(String uid, String itemId);
}

/// Stores favourites in `users/{uid}/favourites/{itemId}`: the fields of
/// [FavouriteItem.toJson] plus a server `updatedAt` timestamp.
class FirestoreFavouritesRemote implements FavouritesRemote {
  FirestoreFavouritesRemote({AuthRepository? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? AuthRepository(),
        _db = firestore ?? FirebaseFirestore.instance;

  static const subcollection = 'favourites';

  final AuthRepository _auth;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _favourites(String uid) =>
      _db.collection('users').doc(uid).collection(subcollection);

  @override
  Stream<String?> get userIdChanges =>
      _auth.authStateChanges.map((user) => user?.uid);

  @override
  Future<List<FavouriteItem>> fetch(String uid) async {
    final snap = await _favourites(uid).get();
    final items = <FavouriteItem>[];
    for (final doc in snap.docs) {
      try {
        items.add(FavouriteItem.fromJson(doc.data()));
      } catch (e) {
        debugPrint('FavouritesStore: skipping malformed favourite ${doc.id}: $e');
      }
    }
    return items;
  }

  @override
  Future<void> put(String uid, FavouriteItem item) =>
      _favourites(uid).doc(item.id).set({
        ...item.toJson(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> delete(String uid, String itemId) =>
      _favourites(uid).doc(itemId).delete();
}

/// Favourite routes and meals.
///
/// Meal favourites are kept in shared_preferences, which stays the source of
/// truth. While a user is signed in they are also mirrored to Firestore: on
/// sign-in (and on first load) remote items are merged into the local list,
/// and every add/remove is written to the remote copy without waiting for it.
class FavouritesStore extends ChangeNotifier {
  FavouritesStore._();

  static final FavouritesStore instance = FavouritesStore._();

  /// shared_preferences key holding the favourite meal items as JSON.
  static const storageKey = 'favourites.meals.v1';

  final List<FavouriteItem> _items = [];
  Future<void>? _loading;

  FavouritesRemote? _remote;
  StreamSubscription<String?>? _authSub;
  String? _uid;

  List<FavouriteItem> get all => List.unmodifiable(_items);
  List<FavouriteItem> get routes =>
      _items.where((i) => i.kind == FavouriteKind.route).toList();
  List<FavouriteItem> get meals =>
      _items.where((i) => i.kind == FavouriteKind.meal).toList();

  bool contains(String id) => _items.any((i) => i.id == id);

  static String mealId(Meal m) => 'meal:${m.id}';

  bool isMealFavourite(Meal m) => contains(mealId(m));

  /// Loads saved favourite meals once, then starts remote sync. Safe to call
  /// from several screens; later calls return the same future.
  Future<void> ensureLoaded() => _loading ??= _load().then((_) => _startSync());

  void add(FavouriteItem item) {
    if (contains(item.id)) return;
    _items.add(item);
    _changed();
    if (item.kind == FavouriteKind.meal) {
      _syncRemote('save ${item.id}', (r, uid) => r.put(uid, item));
    }
  }

  void remove(String id) {
    final removed = _items.where((i) => i.id == id).toList();
    _items.removeWhere((i) => i.id == id);
    _changed();
    if (removed.any((i) => i.kind == FavouriteKind.meal)) {
      _syncRemote('delete $id', (r, uid) => r.delete(uid, id));
    }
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

  /// Uses [remote] for sync instead of Firestore. Call before [ensureLoaded].
  @visibleForTesting
  set remoteForTest(FavouritesRemote? remote) => _remote = remote;

  /// Clears in-memory state so tests can start from a fresh store.
  @visibleForTesting
  void resetForTest() {
    _items.clear();
    _loading = null;
    unawaited(_authSub?.cancel());
    _authSub = null;
    _remote = null;
    _uid = null;
  }

  void _changed() {
    notifyListeners();
    unawaited(_save());
  }

  /// Subscribes to auth changes. Remote sync only runs when a remote was
  /// injected or Firebase has been initialised, so widget tests stay offline.
  void _startSync() {
    if (_authSub != null) return;
    final remote = _remote ??=
        Firebase.apps.isNotEmpty ? FirestoreFavouritesRemote() : null;
    if (remote == null) return;
    _authSub = remote.userIdChanges.listen(
      (uid) {
        _uid = uid;
        if (uid != null) unawaited(_mergeRemote(remote, uid));
      },
      onError: (Object e) =>
          debugPrint('FavouritesStore: auth state error: $e'),
    );
  }

  /// Adds remote meal favourites that are missing locally.
  Future<void> _mergeRemote(FavouritesRemote remote, String uid) async {
    try {
      final remoteItems = await remote.fetch(uid);
      // The user may have signed out or switched while fetching.
      if (_uid != uid) return;
      final missing = remoteItems
          .where((i) => i.kind == FavouriteKind.meal && !contains(i.id))
          .toList();
      if (missing.isEmpty) return;
      _items.addAll(missing);
      _changed();
    } catch (e) {
      debugPrint('FavouritesStore: could not merge remote favourites: $e');
    }
  }

  /// Fire-and-forget write to the signed-in user's remote copy.
  void _syncRemote(
    String what,
    Future<void> Function(FavouritesRemote remote, String uid) op,
  ) {
    final remote = _remote;
    final uid = _uid;
    if (remote == null || uid == null) return;
    unawaited(Future(() => op(remote, uid)).catchError((Object e) {
      debugPrint('FavouritesStore: could not $what remotely: $e');
    }));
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
