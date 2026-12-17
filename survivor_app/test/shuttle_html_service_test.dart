import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:survivor_app/services/shuttle_html_service.dart';

void main() {
  test('fetches shuttle schedule HTML', () async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.toString(), ShuttleHtmlService.scheduleUrl);

      return http.Response('<html><body>Shuttle schedule</body></html>', 200);
    });

    final service = ShuttleHtmlService(client: client);

    expect(await service.fetchScheduleHtml(), contains('Shuttle schedule'));
  });

  test('preserves Turkish characters', () async {
    final client = MockClient((request) async {
      return http.Response(
        '<html>Kad\u0131k\u00f6y - Kurtk\u00f6y</html>',
        200,
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
    });

    final service = ShuttleHtmlService(client: client);

    expect(
      await service.fetchScheduleHtml(),
      contains('Kad\u0131k\u00f6y - Kurtk\u00f6y'),
    );
  });

  test('throws on HTTP failure', () async {
    final client = MockClient((request) async {
      return http.Response('Server error', 500);
    });

    final service = ShuttleHtmlService(client: client);

    await expectLater(service.fetchScheduleHtml(), throwsA(isA<Exception>()));
  });

  test('rejects empty HTML response', () async {
    final client = MockClient((request) async {
      return http.Response('   ', 200);
    });

    final service = ShuttleHtmlService(client: client);

    await expectLater(
      service.fetchScheduleHtml(),
      throwsA(isA<FormatException>()),
    );
  });

  test('propagates network failures', () async {
    final client = MockClient((request) async {
      throw http.ClientException('Network unavailable');
    });

    final service = ShuttleHtmlService(client: client);

    await expectLater(
      service.fetchScheduleHtml(),
      throwsA(isA<http.ClientException>()),
    );
  });
}
