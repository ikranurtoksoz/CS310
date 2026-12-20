import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:survivor_app/providers/auth_provider.dart';

import 'auth_provider_test.dart' show FakeAuthRepository, FakeUser, flushEvents;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAuthRepository repository;
  late AuthProvider provider;

  AuthProvider start() =>
      AuthProvider(repository, cancelReminders: () async {});

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repository = FakeAuthRepository();
    provider = start();
  });

  Future<void> signIn() async {
    repository.authController.add(FakeUser());
    await flushEvents();
  }

  test('saves settings to the account and keeps them on the device', () async {
    await signIn();

    final saved = await provider.updatePreferences(
      defaultDestination: 'Sabancı',
      notifications: false,
    );

    expect(saved, isTrue);
    expect(repository.savedPreferences, {
      'uid': 'test-uid',
      'defaultDestination': 'Sabancı',
      'notifications': false,
    });

    // A restarted app shows them before the profile arrives.
    repository = FakeAuthRepository();
    provider = start();
    await signIn();

    expect(provider.defaultDestination, 'Sabancı');
    expect(provider.notifications, isFalse);
  });

  test('reports a failed account update', () async {
    await signIn();
    repository.failure = Exception('offline');

    expect(await provider.updatePreferences(notifications: false), isFalse);
  });

  test('saves nothing when signed out', () async {
    expect(await provider.updatePreferences(notifications: false), isFalse);
    expect(repository.savedPreferences, isEmpty);
  });
}
