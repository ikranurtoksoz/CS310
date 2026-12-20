import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart'
    show User, FirebaseAuthException;
import 'package:flutter_test/flutter_test.dart';

import 'package:survivor_app/models/app_user.dart';
import 'package:survivor_app/providers/auth_provider.dart';
import 'package:survivor_app/services/auth_repository.dart';

class FakeUser implements User {
  @override
  String get uid => 'test-uid';

  @override
  String? get displayName => 'Test Student';

  @override
  String? get email => 'student@example.com';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAuthRepository implements AuthRepository {
  final authController = StreamController<User?>.broadcast();
  final profileController = StreamController<AppUser?>.broadcast();

  Object? failure;
  Completer<void>? pending;
  String? lastEmail;
  String? lastName;
  String? lastPassword;

  @override
  Stream<User?> get authStateChanges => authController.stream;

  @override
  User? get currentUser => null;

  @override
  Stream<AppUser?> watchUser(String uid) => profileController.stream;

  Future<void> execute() async {
    if (failure != null) throw failure!;
    if (pending != null) await pending!.future;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    lastEmail = email;
    lastPassword = password;
    await execute();
  }

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    lastName = name;
    lastEmail = email;
    lastPassword = password;
    await execute();
  }

  final savedPreferences = <String, Object?>{};

  @override
  Future<void> updatePreferences(
    String uid, {
    String? defaultDestination,
    bool? notifications,
  }) async {
    await execute();
    savedPreferences.addAll({
      'uid': uid,
      'defaultDestination': ?defaultDestination,
      'notifications': ?notifications,
    });
  }

  @override
  Future<void> resetPassword(String email) async {
    lastEmail = email;
    await execute();
  }

  @override
  Future<void> signOut() async {
    await execute();
    authController.add(null);
  }

  Future<void> close() async {
    await authController.close();
    await profileController.close();
  }
}

Future<void> flushEvents() async {
  await Future<void>.delayed(Duration.zero);
}

void main() {
  late FakeAuthRepository repository;
  late AuthProvider provider;
  late int reminderCleanupCalls;

  setUp(() {
    repository = FakeAuthRepository();
    reminderCleanupCalls = 0;

    provider = AuthProvider(
      repository,
      cancelReminders: () async {
        reminderCleanupCalls++;
      },
    );
  });

  tearDown(() async {
    provider.dispose();
    await repository.close();
  });

  test('01 - Initial authentication state', () {
    expect(provider.isInitializing, isTrue);
    expect(provider.isLoggedIn, isFalse);
    expect(provider.isAdmin, isFalse);
    expect(provider.isLoading, isFalse);
  });

  test('02 - Unauthenticated state completes initialization', () async {
    repository.authController.add(null);
    await flushEvents();

    expect(provider.isInitializing, isFalse);
    expect(provider.isLoggedIn, isFalse);
  });

  test('03 - Sign in forwards credentials', () async {
    final result = await provider.signIn(
      email: 'student@example.com',
      password: 'test-password',
    );

    expect(result, isTrue);
    expect(repository.lastEmail, 'student@example.com');
    expect(repository.lastPassword, 'test-password');
    expect(provider.isLoading, isFalse);
  });

  test('04 - Invalid credentials return a friendly error', () async {
    repository.failure = FirebaseAuthException(code: 'invalid-credential');

    final result = await provider.signIn(
      email: 'student@example.com',
      password: 'wrong-password',
    );

    expect(result, isFalse);
    expect(provider.errorMessage, 'Incorrect email or password.');
    expect(provider.isLoading, isFalse);
  });

  test('05 - Registration forwards user details', () async {
    final result = await provider.signUp(
      name: 'Test Student',
      email: 'student@example.com',
      password: 'test-password',
    );

    expect(result, isTrue);
    expect(repository.lastName, 'Test Student');
    expect(repository.lastEmail, 'student@example.com');
    expect(repository.lastPassword, 'test-password');
  });

  test('06 - Duplicate email registration is handled', () async {
    repository.failure = FirebaseAuthException(code: 'email-already-in-use');

    final result = await provider.signUp(
      name: 'Test Student',
      email: 'student@example.com',
      password: 'test-password',
    );

    expect(result, isFalse);
    expect(provider.errorMessage, 'This email is already registered.');
  });

  test('07 - Password reset forwards email', () async {
    expect(await provider.resetPassword('student@example.com'), isTrue);
    expect(repository.lastEmail, 'student@example.com');
  });

  test('08 - Network errors are handled', () async {
    repository.failure = FirebaseAuthException(code: 'network-request-failed');

    expect(await provider.resetPassword('student@example.com'), isFalse);
    expect(provider.errorMessage, 'Check your internet connection.');

    provider.clearError();
    expect(provider.errorMessage, isNull);
  });

  test('09 - Loading prevents duplicate requests', () async {
    repository.pending = Completer<void>();

    final first = provider.resetPassword('student@example.com');

    expect(provider.isLoading, isTrue);
    expect(await provider.resetPassword('student@example.com'), isFalse);

    repository.pending!.complete();

    expect(await first, isTrue);
    expect(provider.isLoading, isFalse);
  });

  test('10 - User profile and admin role are loaded', () async {
    repository.authController.add(FakeUser());
    await flushEvents();

    repository.profileController.add(
      AppUser(
        uid: 'test-uid',
        name: 'Admin Student',
        email: 'admin@example.com',
        role: 'admin',
      ),
    );
    await flushEvents();

    expect(provider.isLoggedIn, isTrue);
    expect(provider.isAdmin, isTrue);
    expect(provider.isInitializing, isFalse);
    expect(provider.name, 'Admin Student');
    expect(provider.email, 'admin@example.com');
  });

  test('11 - Profile loading errors are handled', () async {
    repository.authController.add(FakeUser());
    await flushEvents();

    repository.profileController.addError(StateError('Profile unavailable'));
    await flushEvents();

    expect(provider.profileError, 'Could not load your profile.');
    expect(provider.isInitializing, isFalse);
    expect(provider.appUser, isNull);
    expect(provider.isAdmin, isFalse);
  });

  test('12 - Sign out clears authentication state', () async {
    repository.authController.add(FakeUser());
    await flushEvents();

    expect(provider.isLoggedIn, isTrue);
    expect(await provider.signOut(), isTrue);

    await flushEvents();

    expect(provider.isLoggedIn, isFalse);
    expect(provider.appUser, isNull);
    expect(provider.isAdmin, isFalse);
    expect(reminderCleanupCalls, 1);
  });
}
