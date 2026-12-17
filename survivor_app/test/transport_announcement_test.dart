import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:survivor_app/models/transport_announcement.dart';
import 'package:survivor_app/services/iett_api_service.dart';

Map<String, dynamic> sampleAnnouncement() => {
  'route_code': 'KM18',
  'route_name': 'KM18 Test Route',
  'type': 'SEFER IPTALI',
  'updated_at': '2026-12-17 10:00:00',
  'message': '13:30 seferi iptal edilmiştir.',
};

void main() {
  group('TransportAnnouncement model', () {
    test('Parses all announcement fields', () {
      final announcement = TransportAnnouncement.fromJson(sampleAnnouncement());

      expect(announcement.routeCode, 'KM18');
      expect(announcement.routeName, 'KM18 Test Route');
      expect(announcement.type, 'SEFER IPTALI');
      expect(announcement.updatedAt, '2026-12-17 10:00:00');
      expect(announcement.message, '13:30 seferi iptal edilmiştir.');
    });

    test('Rejects missing required fields', () {
      final json = sampleAnnouncement()..remove('message');

      expect(
        () => TransportAnnouncement.fromJson(json),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects invalid field types', () {
      final json = sampleAnnouncement()..['type'] = 123;

      expect(
        () => TransportAnnouncement.fromJson(json),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('IettApiService announcements', () {
    IettApiService createService(String body, {int statusCode = 200}) {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/v1/routes/KM18/announcements');

        return http.Response.bytes(
          utf8.encode(body),
          statusCode,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = IettApiService(client: client);
      addTearDown(service.dispose);

      return service;
    }

    test('Fetches KM18 announcements successfully', () async {
      final service = createService(jsonEncode([sampleAnnouncement()]));

      final result = await service.fetchKm18Announcements();

      expect(result.length, 1);
      expect(result.first.routeCode, 'KM18');
      expect(result.first.type, 'SEFER IPTALI');
    });

    test('Handles multiple announcements', () async {
      final second = sampleAnnouncement()
        ..['type'] = 'GUZERGAH DEGISIKLIGI'
        ..['message'] = 'Geçici güzergâh değişikliği.';

      final service = createService(jsonEncode([sampleAnnouncement(), second]));

      final result = await service.fetchKm18Announcements();

      expect(result.length, 2);
      expect(result.last.type, 'GUZERGAH DEGISIKLIGI');
    });

    test('Handles an empty announcement list', () async {
      final service = createService('[]');

      final result = await service.fetchKm18Announcements();

      expect(result, isEmpty);
    });

    test('Throws an exception on HTTP error', () async {
      final service = createService('Server error', statusCode: 500);

      await expectLater(
        service.fetchKm18Announcements(),
        throwsA(isA<Exception>()),
      );
    });

    test('Rejects an invalid JSON structure', () async {
      final service = createService('{"error": "Invalid data"}');

      await expectLater(
        service.fetchKm18Announcements(),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects invalid announcement records', () async {
      final service = createService('[123]');

      await expectLater(
        service.fetchKm18Announcements(),
        throwsA(isA<FormatException>()),
      );
    });

    test('Rejects announcements with missing fields', () async {
      final json = sampleAnnouncement()..remove('updated_at');
      final service = createService(jsonEncode([json]));

      await expectLater(
        service.fetchKm18Announcements(),
        throwsA(isA<FormatException>()),
      );
    });

    test('Preserves Turkish characters', () async {
      final json = sampleAnnouncement()
        ..['type'] = 'GÜZERGÂH DEĞİŞİKLİĞİ'
        ..['message'] = 'Yoğun trafik nedeniyle güzergâh değişti.';

      final service = createService(jsonEncode([json]));

      final result = await service.fetchKm18Announcements();

      expect(result.first.type, 'GÜZERGÂH DEĞİŞİKLİĞİ');
      expect(result.first.message, 'Yoğun trafik nedeniyle güzergâh değişti.');
    });
  });
}
