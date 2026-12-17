import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survivor_app/models/transport_announcement.dart';
import 'package:survivor_app/providers/announcement_provider.dart';
import 'package:survivor_app/services/iett_api_service.dart';
import 'package:survivor_app/widgets/transport_announcement_card.dart';

const sampleAnnouncement = TransportAnnouncement(
  routeCode: 'KM18',
  routeName: 'KM18 Test Route',
  type: 'SEFER IPTALI',
  updatedAt: '2026-12-17 10:00:00',
  message: '13:30 seferi iptal edilmiştir.',
);

class FakeAnnouncementService extends IettApiService {
  List<TransportAnnouncement> result = [];
  bool shouldFail = false;
  int callCount = 0;

  Completer<List<TransportAnnouncement>>? pending;

  @override
  Future<List<TransportAnnouncement>> fetchKm18Announcements() async {
    callCount++;

    if (shouldFail) {
      throw Exception('Network error');
    }

    if (pending != null) {
      return pending!.future;
    }

    return result;
  }
}

void main() {
  late FakeAnnouncementService service;
  late AnnouncementProvider provider;

  setUp(() {
    service = FakeAnnouncementService();
    provider = AnnouncementProvider(service: service);
  });

  tearDown(() {
    provider.dispose();
    service.dispose();
  });

  group('AnnouncementProvider', () {
    test('Has correct initial state', () {
      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.hasError, isFalse);
      expect(provider.isEmpty, isFalse);
      expect(provider.announcements, isEmpty);
    });

    test('Loads announcements successfully', () async {
      service.result = [sampleAnnouncement];

      await provider.loadAnnouncements();

      expect(provider.hasLoaded, isTrue);
      expect(provider.isLoading, isFalse);
      expect(provider.hasError, isFalse);
      expect(provider.announcements.length, 1);
      expect(provider.announcements.first.message, sampleAnnouncement.message);
    });

    test('Handles empty announcements', () async {
      await provider.loadAnnouncements();

      expect(provider.hasLoaded, isTrue);
      expect(provider.isEmpty, isTrue);
      expect(provider.hasError, isFalse);
    });

    test('Handles API errors', () async {
      service.shouldFail = true;

      await provider.loadAnnouncements();

      expect(provider.hasError, isTrue);
      expect(provider.isLoading, isFalse);
      expect(provider.isEmpty, isFalse);
      expect(provider.announcements, isEmpty);
    });

    test('Refresh replaces previous announcements', () async {
      service.result = [sampleAnnouncement];

      await provider.loadAnnouncements();

      service.result = [];

      await provider.refresh();

      expect(provider.announcements, isEmpty);
      expect(provider.isEmpty, isTrue);
      expect(service.callCount, 2);
    });

    test('Recovers after an API error', () async {
      service.shouldFail = true;

      await provider.loadAnnouncements();

      expect(provider.hasError, isTrue);

      service.shouldFail = false;
      service.result = [sampleAnnouncement];

      await provider.refresh();

      expect(provider.hasError, isFalse);
      expect(provider.hasLoaded, isTrue);
      expect(provider.announcements.length, 1);
    });

    test('Prevents duplicate concurrent requests', () async {
      service.pending = Completer<List<TransportAnnouncement>>();

      final firstRequest = provider.loadAnnouncements();

      expect(provider.isLoading, isTrue);

      await provider.loadAnnouncements();

      expect(service.callCount, 1);

      service.pending!.complete([sampleAnnouncement]);

      await firstRequest;

      expect(provider.isLoading, isFalse);
      expect(provider.announcements.length, 1);
    });

    test('Clears stale announcements after failure', () async {
      service.result = [sampleAnnouncement];

      await provider.loadAnnouncements();

      service.shouldFail = true;

      await provider.refresh();

      expect(provider.hasError, isTrue);
      expect(provider.announcements, isEmpty);
      expect(provider.isEmpty, isFalse);
    });

    test('Announcement list cannot be modified externally', () async {
      service.result = [sampleAnnouncement];

      await provider.loadAnnouncements();

      expect(() => provider.announcements.clear(), throwsUnsupportedError);
    });
  });

  group('TransportAnnouncementCard', () {
    Future<void> renderCard(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TransportAnnouncementCard(provider: provider)),
        ),
      );
    }

    testWidgets('Displays initial state', (tester) async {
      await renderCard(tester);

      expect(find.text('KM18 Service Announcements'), findsOneWidget);

      expect(find.text('Check for service announcements.'), findsOneWidget);
    });

    testWidgets('Displays empty state', (tester) async {
      await provider.loadAnnouncements();

      await renderCard(tester);

      expect(find.text('No active announcements reported.'), findsOneWidget);
    });

    testWidgets('Displays cancellation announcement', (tester) async {
      service.result = [sampleAnnouncement];

      await provider.loadAnnouncements();

      await renderCard(tester);

      expect(find.text('SEFER IPTALI'), findsOneWidget);

      expect(find.text('13:30 seferi iptal edilmiştir.'), findsOneWidget);

      expect(find.text('Updated: 2026-12-17 10:00:00'), findsOneWidget);
    });

    testWidgets('Displays API error state', (tester) async {
      service.shouldFail = true;

      await provider.loadAnnouncements();

      await renderCard(tester);

      expect(find.text('Unable to check KM18 announcements.'), findsOneWidget);

      expect(find.text('No active announcements reported.'), findsNothing);
    });

    testWidgets('Displays loading indicator', (tester) async {
      service.pending = Completer<List<TransportAnnouncement>>();

      final request = provider.loadAnnouncements();

      await renderCard(tester);

      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      service.pending!.complete([]);

      await request;
      await tester.pumpAndSettle();

      expect(find.byType(LinearProgressIndicator), findsNothing);

      expect(find.text('No active announcements reported.'), findsOneWidget);
    });

    testWidgets('Refresh button updates announcements', (tester) async {
      await provider.loadAnnouncements();

      await renderCard(tester);

      service.result = [sampleAnnouncement];

      await tester.tap(find.byTooltip('Refresh announcements'));

      await tester.pumpAndSettle();

      expect(service.callCount, 2);

      expect(find.text(sampleAnnouncement.message), findsOneWidget);
    });
  });
}
