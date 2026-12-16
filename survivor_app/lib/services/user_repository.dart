import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_profile.dart';

/// Data access for the signed-in user's profile and preferences.
/// A Firestore implementation (`users/{uid}`) replaces the local one once
/// Firebase Authentication is set up.
abstract class UserRepository {
  Future<UserProfile> load();
  Future<void> save(UserProfile profile);
}

class LocalUserRepository implements UserRepository {
  static const _key = 'user_profile';

  /// Demo account used until real authentication exists.
  static const demoAdmin = UserProfile(
    name: 'Esra Yağışan',
    email: 'esra.yagisan@sabanciuniv.edu',
    role: UserRole.admin,
  );

  @override
  Future<UserProfile> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return demoAdmin;
    try {
      return UserProfile.fromMap(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return demoAdmin; // unreadable stored value
    }
  }

  @override
  Future<void> save(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(_key, jsonEncode(profile.toMap()));
    if (!ok) throw Exception('Could not save the profile');
  }
}
