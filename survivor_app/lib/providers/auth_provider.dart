import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';
import '../services/auth_repository.dart';
import '../services/favorite_service.dart';
import '../services/transport_reminder_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthRepository _repository;

  final Future<void> Function() _cancelReminders;

  AuthProvider(this._repository, {Future<void> Function()? cancelReminders})
    : _cancelReminders =
          cancelReminders ??
          (() => TransportReminderService.instance.cancelAllReminders()) {
    _authSubscription = _repository.authStateChanges.listen(_onAuthChanged);
  }

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<AppUser?>? _userSubscription;

  User? _firebaseUser;
  AppUser? _appUser;

  bool _initializing = true;
  bool _loading = false;
  String? _errorMessage;
  String? _profileError;

  User? get firebaseUser => _firebaseUser;
  AppUser? get appUser => _appUser;

  bool get isInitializing => _initializing;
  bool get isLoading => _loading;
  bool get isLoggedIn => _firebaseUser != null;
  bool get isAdmin => _appUser?.isAdmin ?? false;

  String? get errorMessage => _errorMessage;
  String? get profileError => _profileError;

  String get name => _appUser?.name ?? _firebaseUser?.displayName ?? 'User';

  String get email => _appUser?.email ?? _firebaseUser?.email ?? '';

  void _onAuthChanged(User? user) {
    _userSubscription?.cancel();

    if (FavoriteService.currentUid != user?.uid) {
      unawaited(
        FavoriteService.unbindUser().catchError((Object error) {
          debugPrint('Favorite cleanup failed: $error');
        }),
      );
    }

    if (_firebaseUser != null && _firebaseUser?.uid != user?.uid) {
      unawaited(
        _cancelReminders().catchError((Object error) {
          debugPrint('Reminder cleanup failed: $error');
        }),
      );
    }

    _firebaseUser = user;
    _appUser = null;
    _profileError = null;

    if (user == null) {
      _initializing = false;
      notifyListeners();
      return;
    }

    _initializing = true;
    notifyListeners();

    _userSubscription = _repository
        .watchUser(user.uid)
        .listen(
          (profile) {
            if (_firebaseUser?.uid != user.uid) return;

            if (profile != null && FavoriteService.currentUid != user.uid) {
              unawaited(
                FavoriteService.bindUser(user.uid).catchError((Object error) {
                  debugPrint('Favorite initialization failed: $error');
                }),
              );
            }

            _appUser = profile;
            _profileError = null;
            _initializing = false;
            notifyListeners();
          },
          onError: (Object error) {
            if (_firebaseUser?.uid != user.uid) return;

            _appUser = null;
            _profileError = 'Could not load your profile.';
            _initializing = false;
            notifyListeners();
          },
        );
  }

  Future<bool> signIn({required String email, required String password}) {
    return _execute(() => _repository.signIn(email: email, password: password));
  }

  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
  }) {
    return _execute(
      () => _repository.signUp(name: name, email: email, password: password),
    );
  }

  Future<bool> resetPassword(String email) {
    return _execute(() => _repository.resetPassword(email));
  }

  Future<bool> signOut() {
    return _execute(_repository.signOut);
  }

  Future<bool> _execute(Future<void> Function() action) async {
    if (_loading) return false;

    _loading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await action();
      return true;
    } on FirebaseAuthException catch (e) {
      _errorMessage = _mapError(e.code);
      return false;
    } catch (_) {
      _errorMessage = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  String _mapError(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';

      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return 'Incorrect email or password.';

      case 'email-already-in-use':
        return 'This email is already registered.';

      case 'weak-password':
        return 'Please choose a stronger password.';

      case 'user-disabled':
        return 'This account has been disabled.';

      case 'too-many-requests':
        return 'Too many attempts. Try again later.';

      case 'network-request-failed':
        return 'Check your internet connection.';

      case 'operation-not-allowed':
        return 'This sign-in method is not enabled.';

      default:
        return 'Authentication failed. Please try again.';
    }
  }

  @override
  void dispose() {
    unawaited(FavoriteService.unbindUser());
    _authSubscription?.cancel();
    _userSubscription?.cancel();
    super.dispose();
  }
}
