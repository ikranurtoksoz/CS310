import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survivor_app/models/admin_entry.dart';
import 'package:survivor_app/models/meal.dart';
import 'package:survivor_app/models/app_user.dart';
import 'package:survivor_app/providers/admin_provider.dart';
import 'package:survivor_app/services/admin_repository.dart';

MenuEntry _dish(String name) => MenuEntry(
  id: '1',
  location: DiningLocation.piazza,
  date: DateTime(2026, 12, 10),
  category: 'Pide',
  name: name,
  priceTl: 90,
  updatedAt: DateTime(2026, 12, 10, 9),
  updatedBy: 'a@b.c',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const admin = AppUser(
    uid: 'a1',
    name: 'Admin',
    email: 'admin@sabanciuniv.edu',
    role: 'admin',
  );

  Future<AdminProvider> open() async {
    final p = AdminProvider(LocalAdminRepository());
    await p.load();
    return p;
  }

  test('create, update and delete persist across reloads', () async {
    final first = await open();
    expect(await first.save(_dish('Pide'), admin), isTrue);
    expect((await open()).menus.single.name, 'Pide');

    await first.save(_dish('Lahmacun'), admin);
    expect((await open()).menus.single.name, 'Lahmacun');

    await first.delete('1', admin);
    expect((await open()).entries, isEmpty);
  });

  test('a standard user cannot write', () async {
    final p = await open();
    const user = AppUser(uid: 'u1', name: 'U', email: 'u@b.c');
    expect(await p.save(_dish('Pide'), user), isFalse);
    expect(p.entries, isEmpty);
  });

  test('incomplete records are skipped instead of crashing', () {
    expect(MenuEntry.fromMap({'name': 'x'}), isNull);
    expect(TimetableEntry.fromMap({'time': '99:99'}), isNull);
  });

  test('unreadable storage shows an error state', () async {
    SharedPreferences.setMockInitialValues({'admin_entries': 'not json'});
    expect((await open()).error, isNotNull);
  });
}
