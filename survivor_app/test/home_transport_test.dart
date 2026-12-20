import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survivor_app/models/route.dart';
import 'package:survivor_app/providers/admin_provider.dart';
import 'package:survivor_app/providers/announcement_provider.dart';
import 'package:survivor_app/providers/auth_provider.dart';
import 'package:survivor_app/providers/transport_state.dart';
import 'package:survivor_app/screens/home_screen.dart';
import 'package:survivor_app/services/admin_repository.dart';
import 'package:survivor_app/services/transport_repository.dart';
import 'package:survivor_app/utils/transport_day.dart';

import 'home_profile_admin_test.dart' show FakeAuthProvider;

TransportRoute _route(String name, String type, String destination) =>
    TransportRoute(
      id: name,
      name: name,
      origin: 'Sabanci University',
      destination: destination,
      dayType: TransportDay.fromDate(DateTime.now()),
      departureTimes: const ['23:59'],
      transportType: type,
    );

class _FailingRepository implements TransportRepository {
  @override
  Stream<List<TransportRoute>> watchAll() => Stream.error('offline');
}

Future<void> _pump(
  WidgetTester tester,
  TransportRepository bus, {
  String destination = 'Kadıköy',
}) async {
  final transport = TransportState(
    busRepository: bus,
    shuttleRepository: MockTransportRepository(
      routes: [
        _route('Kadıköy Shuttle', 'Shuttle', 'Kadıköy'),
        TransportRoute(
          id: 'back',
          name: 'Kadıköy Shuttle',
          origin: 'Kadikoy',
          destination: 'Sabanci University',
          dayType: TransportDay.fromDate(DateTime.now()),
          departureTimes: const ['23:58'],
          transportType: 'Shuttle',
        ),
      ],
    ),
    announcementProvider: AnnouncementProvider(),
  )..load();
  addTearDown(transport.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => FakeAuthProvider(false, destination: destination),
        ),
        ChangeNotifierProvider(
          create: (_) => AdminProvider(LocalAdminRepository()),
        ),
      ],
      child: MaterialApp(
        home: HomeScreen(
          userName: 'T',
          transportState: transport,
          onSeeAllDepartures: () {},
          onSeeFullMenus: () {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('shows API KM18 and Firestore shuttle departures', (
    tester,
  ) async {
    await _pump(
      tester,
      MockTransportRepository(routes: [_route('KM18', 'Bus', 'Kurtkoy')]),
    );

    expect(find.text('Kadıköy Shuttle → Kadıköy'), findsOneWidget);
    expect(find.textContaining('Next: 23:59'), findsNWidgets(2));
  });

  testWidgets('choosing Sabancı shows the way to campus', (tester) async {
    await _pump(
      tester,
      MockTransportRepository(routes: const []),
      destination: 'Sabancı',
    );

    expect(find.text('Kadıköy Shuttle → Sabanci University'), findsOneWidget);
    expect(find.text('Kadıköy Shuttle → Kadıköy'), findsNothing);
  });

  testWidgets('a failing KM18 API offers a retry', (tester) async {
    await _pump(tester, _FailingRepository());

    expect(find.textContaining('Tap to retry.'), findsOneWidget);
    expect(find.text('No departures today'), findsNothing);
  });
}
