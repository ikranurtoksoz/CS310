import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../data/mock_meals.dart';
import '../models/meal.dart';

/// Source of dining menus.
abstract class MenuRepository {
  /// Meals served at [location] on ISO [weekday] (1 = Monday … 7 = Sunday).
  Stream<List<Meal>> watch(DiningLocation location, int weekday);

  /// Every meal at every location, e.g. for search.
  Stream<List<Meal>> watchAll();
}

/// In-memory repository backed by [mockMeals].
class MockMenuRepository implements MenuRepository {
  MockMenuRepository({List<Meal>? meals}) : _meals = meals ?? mockMeals;

  final List<Meal> _meals;

  @override
  Stream<List<Meal>> watch(DiningLocation location, int weekday) {
    return Stream.value(_meals
        .where((m) =>
            m.location == location &&
            (m.weekdays == null || m.weekdays!.contains(weekday)))
        .toList());
  }

  @override
  Stream<List<Meal>> watchAll() => Stream.value(List.of(_meals));
}

/// Repository reading the Firestore `menus` collection.
///
/// Requires Firebase to be initialised before it is constructed. Without an
/// injected [firestore], the constructor turns on offline persistence for
/// [FirebaseFirestore.instance], so create it before any other Firestore use.
class FirestoreMenuRepository implements MenuRepository {
  FirestoreMenuRepository({this.firestore}) {
    if (firestore == null) enableOfflinePersistence(FirebaseFirestore.instance);
  }

  static const collection = 'menus';

  /// Injected instance (for tests); defaults to [FirebaseFirestore.instance].
  final FirebaseFirestore? firestore;

  @override
  Stream<List<Meal>> watch(DiningLocation location, int weekday) {
    final db = firestore ?? FirebaseFirestore.instance;
    return db
        .collection(collection)
        .where('location', isEqualTo: location.name)
        .where('weekdays', arrayContains: weekday)
        .snapshots()
        .map((snap) => [
              for (final doc in snap.docs) Meal.fromMap(doc.data(), id: doc.id),
            ]);
  }

  @override
  Stream<List<Meal>> watchAll() {
    final db = firestore ?? FirebaseFirestore.instance;
    return db.collection(collection).snapshots().map((snap) => [
          for (final doc in snap.docs) Meal.fromMap(doc.data(), id: doc.id),
        ]);
  }
}

bool _persistenceConfigured = false;

/// Enables the Firestore offline cache so menus stay readable without a
/// network connection. Runs once; later calls do nothing.
///
/// Settings must be applied before any other call on [db]. On web,
/// cloud_firestore 7 has no `enablePersistence()`; `persistenceEnabled` in
/// [Settings] selects the persistent IndexedDB cache instead. That can fail
/// (e.g. private browsing or Firestore already in use), so it is guarded and
/// the app falls back to the memory cache.
void enableOfflinePersistence(FirebaseFirestore db) {
  if (_persistenceConfigured) return;
  _persistenceConfigured = true;
  if (kIsWeb) {
    try {
      db.settings = const Settings(persistenceEnabled: true);
    } catch (e) {
      debugPrint('Firestore: offline persistence unavailable on web: $e');
    }
  } else {
    db.settings = const Settings(persistenceEnabled: true);
  }
}

/// Repository used by the dining screens. Defaults to the mock so widget tests
/// run without Firebase; `main.dart` switches it to [FirestoreMenuRepository]
/// right after Firebase is initialised.
MenuRepository menuRepository = MockMenuRepository();
