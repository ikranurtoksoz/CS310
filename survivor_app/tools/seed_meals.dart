// Seeds the Firestore `menus` collection from `mockMeals`.
//
// firestore.rules only lets admins write `menus`, so the script first signs in
// with an admin account given at build time:
//
//   flutter run -t tools/seed_meals.dart \
//     --dart-define=SEED_EMAIL=<admin email> \
//     --dart-define=SEED_PASSWORD=<admin password>
//
// The account must exist in Firebase Auth and its `users/{uid}` document must
// have `role: 'admin'`. The script stops with an error if a define is missing,
// sign-in fails, or the user is not an admin.
//
// cloud_firestore and firebase_auth are Flutter plugins, so this runs on a
// device or emulator, not with `dart run`.
//
// Each meal is written with document id = meal.id, the fields from
// Meal.toMap(), plus `updatedAt` (server timestamp) and `updatedBy: 'seed'`.
// Existing documents with the same id are overwritten.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:survivor_app/data/mock_meals.dart';
import 'package:survivor_app/firebase_options.dart';
import 'package:survivor_app/models/meal.dart';
import 'package:survivor_app/services/menu_repository.dart';

const _email = String.fromEnvironment('SEED_EMAIL');
const _password = String.fromEnvironment('SEED_PASSWORD');

/// Writes [meals] to the `menus` collection in a single batch.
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

/// Signs in with the SEED_EMAIL / SEED_PASSWORD defines and checks that the
/// account has the admin role. Throws a [StateError] with a readable message
/// otherwise.
Future<User> signInAsAdmin(FirebaseAuth auth, FirebaseFirestore db) async {
  if (_email.isEmpty || _password.isEmpty) {
    throw StateError(
      'SEED_EMAIL and SEED_PASSWORD are required. Run:\n'
      '  flutter run -t tools/seed_meals.dart '
      '--dart-define=SEED_EMAIL=<admin email> '
      '--dart-define=SEED_PASSWORD=<admin password>',
    );
  }

  final User user;
  try {
    final credential = await auth.signInWithEmailAndPassword(
      email: _email.trim(),
      password: _password,
    );
    user = credential.user!;
  } on FirebaseAuthException catch (e) {
    throw StateError('Sign-in failed for $_email: ${e.code} ${e.message ?? ''}');
  }

  final profile = await db.collection('users').doc(user.uid).get();
  final role = profile.data()?['role'];
  if (role != 'admin') {
    await auth.signOut();
    throw StateError(
      '$_email is not an admin (users/${user.uid} role: $role). '
      'Only admins may write "${FirestoreMenuRepository.collection}".',
    );
  }
  return user;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final auth = FirebaseAuth.instance;
  final db = FirebaseFirestore.instance;
  try {
    await signInAsAdmin(auth, db);
    await seedMeals(db);
    debugPrint('Seeded ${mockMeals.length} meals into '
        '"${FirestoreMenuRepository.collection}".');
  } catch (e) {
    debugPrint('seed_meals: FAILED: $e');
    rethrow;
  } finally {
    if (auth.currentUser != null) await auth.signOut();
  }
}
