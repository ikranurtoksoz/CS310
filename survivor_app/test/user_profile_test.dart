import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survivor_app/models/user_profile.dart';
import 'package:survivor_app/providers/user_provider.dart';
import 'package:survivor_app/services/user_repository.dart';

class _FailingSave extends LocalUserRepository {
  @override
  Future<void> save(UserProfile profile) async => throw Exception('offline');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('toMap / fromMap round trip', () {
    const p = UserProfile(
      name: 'A B',
      email: 'a@b.c',
      role: UserRole.admin,
      defaultDestination: 'Pendik',
      notifications: false,
    );
    expect(UserProfile.fromMap(p.toMap()).toMap(), p.toMap());
  });

  test('missing or wrong fields fall back to safe defaults', () {
    final p = UserProfile.fromMap({'role': 5, 'defaultDestination': 'Mars'});
    expect(p.name, 'Guest');
    expect(p.isAdmin, isFalse);
    expect(p.defaultDestination, 'Kadikoy');
    expect(p.notifications, isTrue);
  });

  test('preferences survive a reload', () async {
    final first = UserProvider(LocalUserRepository());
    await first.load();
    await first.setDestination('Kartal');

    final second = UserProvider(LocalUserRepository());
    await second.load();
    expect(second.profile!.defaultDestination, 'Kartal');
  });

  test('a failed save is rolled back', () async {
    final users = UserProvider(_FailingSave());
    await users.load();
    expect(await users.setNotifications(false), isFalse);
    expect(users.profile!.notifications, isTrue);
  });
}
