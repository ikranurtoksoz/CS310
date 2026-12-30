import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survivor_app/services/iett_api_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const schedule = '''
  [
    {
      "route_code": "KM18",
      "route_variant": "KM18_G_D0",
      "direction": "G",
      "day_type": "H",
      "service_type": "Normal",
      "departure_time": "07:20"
    }
  ]
  ''';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  IettApiService createService(String body, int statusCode) {
    final service = IettApiService(
      client: MockClient((_) async {
        return http.Response(body, statusCode);
      }),
    );

    addTearDown(service.dispose);
    return service;
  }

  test('Restores last successful schedule when API fails', () async {
    final onlineService = createService(schedule, 200);

    final onlineResult = await onlineService.fetchKm18Schedule();

    expect(onlineResult.first['departure_time'], '07:20');
    expect(onlineService.scheduleFromCache, isFalse);

    final offlineService = createService('Unavailable', 503);

    final offlineResult = await offlineService.fetchKm18Schedule();

    expect(offlineResult, onlineResult);
    expect(offlineService.scheduleFromCache, isTrue);
  });

  test('Refreshes the cached schedule after a successful request', () async {
    await createService(schedule, 200).fetchKm18Schedule();

    final updatedSchedule = schedule.replaceAll('07:20', '08:30');

    await createService(updatedSchedule, 200).fetchKm18Schedule();

    final offlineService = createService('Unavailable', 503);
    final result = await offlineService.fetchKm18Schedule();

    expect(result.first['departure_time'], '08:30');
  });

  test('Handles corrupted cached data safely', () async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(IettApiService.scheduleCacheKey, 'invalid-json');

    final service = createService('Unavailable', 503);

    await expectLater(service.fetchKm18Schedule(), throwsA(isA<Exception>()));
  });

  test('Returns cached announcements independently of schedule', () async {
    const announcements = '''
    [
      {
        "route_code": "KM18",
        "route_name": "KM18",
        "type": "Cancellation",
        "updated_at": "2026-12-30 10:00:00",
        "message": "Service cancelled"
      }
    ]
    ''';

    await createService(announcements, 200).fetchKm18Announcements();

    final service = createService('Unavailable', 503);
    final result = await service.fetchKm18Announcements();

    expect(result.first.message, 'Service cancelled');
    expect(service.announcementsFromCache, isTrue);
  });
}
