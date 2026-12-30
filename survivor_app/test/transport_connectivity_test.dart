import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survivor_app/models/route.dart';
import 'package:survivor_app/providers/announcement_provider.dart';
import 'package:survivor_app/providers/transport_state.dart';
import 'package:survivor_app/services/iett_api_service.dart';
import 'package:survivor_app/services/transport_repository.dart';

class CountingRepository implements TransportRepository {
  int requests = 0;

  @override
  Stream<List<TransportRoute>> watchAll() {
    requests++;
    return Stream.value(<TransportRoute>[]);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Refreshes transport data when connection returns', () async {
    final changes = StreamController<bool>();
    final busRepository = CountingRepository();
    final shuttleRepository = CountingRepository();

    int announcementRequests = 0;

    final service = IettApiService(
      client: MockClient((_) async {
        announcementRequests++;
        return http.Response('[]', 200);
      }),
    );

    final announcements = AnnouncementProvider(service: service);

    final state = TransportState(
      busRepository: busRepository,
      shuttleRepository: shuttleRepository,
      announcementProvider: announcements,
      onlineChanges: changes.stream,
    );

    addTearDown(() async {
      state.dispose();
      announcements.dispose();
      service.dispose();
      await changes.close();
    });

    state.load();
    await pumpEventQueue();

    expect(busRepository.requests, 1);
    expect(shuttleRepository.requests, 1);

    changes.add(false);
    await pumpEventQueue();

    expect(state.online.value, isFalse);

    changes.add(true);
    await pumpEventQueue();

    expect(state.online.value, isTrue);
    expect(busRepository.requests, 2);
    expect(shuttleRepository.requests, 2);
    expect(announcementRequests, 1);

    changes.add(true);
    await pumpEventQueue();

    expect(busRepository.requests, 2);
    expect(shuttleRepository.requests, 2);
    expect(announcementRequests, 1);
  });
}
