import 'package:cloud_firestore/cloud_firestore.dart';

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

/// Repository reading the Firestore `meals` collection.
///
/// Requires Firebase to be initialised before [watch] is first called.
class FirestoreMenuRepository implements MenuRepository {
  FirestoreMenuRepository({this.firestore});

  static const collection = 'meals';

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

/// Repository used by the dining screens. Swap to [FirestoreMenuRepository]
/// once Firebase is initialised in the app.
MenuRepository menuRepository = MockMenuRepository();
