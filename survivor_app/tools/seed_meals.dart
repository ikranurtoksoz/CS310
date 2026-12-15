// Seeds the Firestore `meals` collection from `mockMeals`.
//
// REQUIRES FIREBASE CONFIG: this script calls Firebase.initializeApp(), which
// only succeeds once the project has its Firebase configuration
// (google-services.json / GoogleService-Info.plist or generated
// firebase_options.dart). It does not run until that configuration exists.
//
// cloud_firestore is a Flutter plugin, so run this on a device or emulator:
//   flutter run -t tools/seed_meals.dart
//
// Each meal is written with document id = meal.id, the fields from
// Meal.toMap(), plus `updatedAt` (server timestamp) and `updatedBy: 'seed'`.
// Existing documents with the same id are overwritten.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:survivor_app/data/mock_meals.dart';
import 'package:survivor_app/models/meal.dart';
import 'package:survivor_app/services/menu_repository.dart';

/// Writes [meals] to the `meals` collection in a single batch.
Future<void> seedMeals(FirebaseFirestore db, {List<Meal> meals = mockMeals}) {
  final batch = db.batch();
  final collection = db.collection(FirestoreMenuRepository.collection);
  for (final meal in meals) {
    batch.set(collection.doc(meal.id), {
      ...meal.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': 'seed',
    });
  }
  return batch.commit();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await seedMeals(FirebaseFirestore.instance);
  debugPrint('Seeded ${mockMeals.length} meals into '
      '"${FirestoreMenuRepository.collection}".');
}
