import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survivor_app/models/app_user.dart';
import 'package:survivor_app/providers/admin_provider.dart';
import 'package:survivor_app/providers/auth_provider.dart';
import 'package:survivor_app/services/admin_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/screens/main_shell.dart';
import 'package:survivor_app/theme/app_theme.dart';

class FakeAuthProvider extends ChangeNotifier implements AuthProvider {
  FakeAuthProvider(this.admin, {this.destination = 'Kadıköy'});

  final String destination;

  final bool admin;
  bool signedOut = false;

  @override
  bool get isAdmin => admin;

  @override
  AppUser? get appUser => AppUser(
    uid: 'u1',
    name: name,
    email: email,
    role: admin ? 'admin' : 'user',
  );

  @override
  String get name => 'Test Student';

  @override
  String get email => 'student@example.com';

  @override
  Future<bool> signOut() async {
    signedOut = true;
    notifyListeners();
    return true;
  }

  @override
  String get defaultDestination => destination;

  @override
  bool get notifications => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app({bool isAdmin = true}) => MultiProvider(
  providers: [
    ChangeNotifierProvider<AuthProvider>(
      create: (_) => FakeAuthProvider(isAdmin),
    ),
    ChangeNotifierProvider(
      create: (_) => AdminProvider(LocalAdminRepository()),
    ),
  ],
  child: MaterialApp(
    theme: AppTheme.lightTheme,
    initialRoute: '/home',
    routes: {
      '/': (_) => const Scaffold(body: Text('Welcome page')),
      '/home': (_) => const MainShell(),
    },
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('Home tab shows greeting, departures and today\'s menus', (
    tester,
  ) async {
    await tester.pumpWidget(_app());

    expect(find.text('Today at campus'), findsOneWidget);
    expect(find.text('KM18 · FROM SABANCI'), findsOneWidget);
    expect(
      find.text('See all departures', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('Admin flow: validation errors on empty save', (tester) async {
    await tester.pumpWidget(_app());

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Role: admin'), findsOneWidget);

    await tester.tap(find.text('Admin: update data'));
    await tester.pumpAndSettle();
    expect(find.text('Timetable entry'), findsOneWidget);

    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();
    expect(find.text('Required'), findsWidgets);
  });

  testWidgets('Standard profile hides admin entries', (tester) async {
    await tester.pumpWidget(_app(isAdmin: false));
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(CircleAvatar));
    await tester.pumpAndSettle();

    expect(find.text('Test Student'), findsOneWidget);
    expect(find.text('Admin: update data'), findsNothing);
    expect(find.text('Clear cached data'), findsNothing);
    expect(find.text('Role: admin'), findsNothing);
  });

  testWidgets('Log out returns to the welcome page', (tester) async {
    await tester.pumpWidget(_app());
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome page'), findsOneWidget);
    final auth =
        tester.element(find.text('Welcome page')).read<AuthProvider>()
            as FakeAuthProvider;
    expect(auth.signedOut, isTrue);
  });

  testWidgets('Valid admin submission shows a confirmation dialog', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Admin: update data'));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Location (Yemekhane'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yemekhane').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Date (date picker)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Dish name'),
      'Mercimek',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Price (TL)'),
      '45',
    );

    await tester.tap(find.text('Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Çorba').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Role: admin'), findsOneWidget);
  });
}
