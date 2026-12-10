import 'package:flutter/foundation.dart';

import '../models/user_profile.dart';
import '../services/user_repository.dart';

/// Shared state for the current user (Home greeting, Profile, Admin access).
class UserProvider extends ChangeNotifier {
  UserProvider(this._repository) {
    load();
  }

  final UserRepository _repository;

  UserProfile? _profile;
  bool _loading = true;
  String? _error;

  UserProfile? get profile => _profile;
  bool get loading => _loading;
  String? get error => _error;
  bool get isAdmin => _profile?.isAdmin ?? false;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _profile = await _repository.load();
    } catch (_) {
      _error = 'Could not load your profile';
    }
    _loading = false;
    notifyListeners();
  }

  Future<bool> setDestination(String destination) =>
      _update((p) => p.copyWith(defaultDestination: destination));

  Future<bool> setNotifications(bool value) =>
      _update((p) => p.copyWith(notifications: value));

  /// Demo only: switches between the admin and standard accounts.
  Future<bool> toggleDemoRole() => _update(
    (p) => p.isAdmin
        ? p.copyWith(
            name: 'Tülin Çevik',
            email: 'tulin.cevik@sabanciuniv.edu',
            role: UserRole.user,
          )
        : p.copyWith(
            name: LocalUserRepository.demoAdmin.name,
            email: LocalUserRepository.demoAdmin.email,
            role: UserRole.admin,
          ),
  );

  /// Applies [change] immediately and rolls back if saving fails.
  Future<bool> _update(UserProfile Function(UserProfile) change) async {
    final before = _profile;
    if (before == null) return false;
    _profile = change(before);
    notifyListeners();
    try {
      await _repository.save(_profile!);
      return true;
    } catch (_) {
      _profile = before;
      notifyListeners();
      return false;
    }
  }
}
