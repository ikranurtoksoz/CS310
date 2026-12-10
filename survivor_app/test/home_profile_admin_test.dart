import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survivor_app/providers/admin_provider.dart';
import 'package:survivor_app/providers/user_provider.dart';
import 'package:survivor_app/services/admin_repository.dart';
import 'package:survivor_app/screens/main_shell.dart';
import 'package:survivor_app/services/user_repository.dart';
import 'package:survivor_app/theme/app_theme.dart';

Widget _app() => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => UserProvider(LocalUserRepository())),
    ChangeNotifierProvider(
      create: (_) => AdminProvider(LocalAdminRepository()),
    ),
  ],
  child: MaterialApp(
    theme: AppTheme.lightTheme,
    routes: {'/welcome': (_) => const Scaffold(body: Text('Welcome page'))},
    home: const MainShell(),
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Home tab shows greeting, departures and today\'s menus', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('Today at campus'), findsOneWidget);
    expect(find.text('KM18 · FROM SABANCI'), findsOneWidget);
    expect(
      find.text('See all departures', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('Admin flow: validation errors on empty save', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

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
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    // Tapping the avatar toggles the demo role.
    await tester.tap(find.byType(CircleAvatar));
    await tester.pumpAndSettle();
    expect(find.text('Admin: update data'), findsNothing);
    expect(find.text('Clear cached data'), findsNothing);
    expect(find.text('Role: admin'), findsNothing);
  });

  testWidgets('Log out returns to the welcome page', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome page'), findsOneWidget);
  });

  testWidgets('Valid admin submission shows a confirmation dialog', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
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

    // The new dish is shown on Home without a manual refresh.
    await tester.tap(find.text('Ana Sayfa'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Mercimek', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('Starring a dining place on Home adds it to Favourites', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    final star = find.byIcon(Icons.star_border).first;
    await tester.ensureVisible(star);
    await tester.pumpAndSettle();
    await tester.tap(star);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Favoriler'));
    await tester.pumpAndSettle();
    expect(find.text('Yemek yeri'), findsOneWidget);
  });
}
