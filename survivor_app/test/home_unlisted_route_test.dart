import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survivor_app/models/admin_entry.dart';
import 'package:survivor_app/models/route_document.dart';
import 'package:survivor_app/providers/admin_provider.dart';
import 'package:survivor_app/providers/auth_provider.dart';
import 'package:survivor_app/screens/main_shell.dart';
import 'package:survivor_app/services/admin_repository.dart';

import 'home_profile_admin_test.dart' show FakeAuthProvider;

/// A stored KM18 document that has fares but no departures.
class _NoScheduleRepository extends LocalAdminRepository {
  @override
  Future<List<AdminEntry>> fetchAll() async => [];

  @override
  Future<List<RouteOption>> fetchRoutes() async => const [
    RouteOption(
      id: 'km18',
      name: 'KM18',
      type: 'Bus',
      origin: 'Sabanci University',
      destination: 'Kurtkoy Mahallesi Metro',
    ),
  ];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a route without stored times is not shown as finished', (
    tester,
  ) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => FakeAuthProvider(false),
          ),
          ChangeNotifierProvider(
            create: (_) => AdminProvider(_NoScheduleRepository()),
          ),
        ],
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Times are not listed here yet'), findsOneWidget);
    expect(find.text('No more departures today'), findsNothing);
  });
}
