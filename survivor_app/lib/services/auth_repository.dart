import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';

class AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user!;

    try {
      await user.updateDisplayName(name.trim());

      final appUser = AppUser(
        uid: user.uid,
        name: name.trim(),
        email: email.trim(),
        role: 'user',
      );

      await _firestore.collection('users').doc(user.uid).set(appUser.toMap());
    } catch (_) {
      try {
        await user.delete();
      } finally {
        await _auth.signOut();
      }
      rethrow;
    }
  }

  Stream<AppUser?> watchUser(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((snapshot) {
      final data = snapshot.data();

      if (data == null) return null;

      return AppUser.fromMap(uid, data);
    });
  }

  /// Saves the Profile settings on the signed-in user's own document.
  Future<void> updatePreferences(
    String uid, {
    String? defaultDestination,
    bool? notifications,
  }) async {
    await _firestore.collection('users').doc(uid).update({
      'defaultDestination': ?defaultDestination,
      'notifications': ?notifications,
    });
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}
