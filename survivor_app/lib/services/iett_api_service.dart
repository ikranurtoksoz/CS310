import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/transport_announcement.dart';

class IettApiService {
  final http.Client _client;

  IettApiService({http.Client? client}) : _client = client ?? http.Client();

  static const String _baseUrl = 'https://iettapi.pcislocked.net/v1';

  Future<List<Map<String, dynamic>>> fetchKm18Schedule() async {
    final uri = Uri.parse('$_baseUrl/routes/KM18/schedule');

    final response = await _client
        .get(uri)
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('Failed to load KM18 schedule: ${response.statusCode}');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));

    if (decoded is! List) {
      throw const FormatException('Invalid KM18 schedule response');
    }

    return decoded.map<Map<String, dynamic>>((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid KM18 schedule record');
      }

      return item;
    }).toList();
  }

  Future<List<TransportAnnouncement>> fetchKm18Announcements() async {
    final uri = Uri.parse('$_baseUrl/routes/KM18/announcements');

    final response = await _client
        .get(uri)
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to load KM18 announcements: ${response.statusCode}',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));

    if (decoded is! List) {
      throw const FormatException('Invalid KM18 announcements response');
    }

    return decoded.map<TransportAnnouncement>((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid KM18 announcement record');
      }

      return TransportAnnouncement.fromJson(item);
    }).toList();
  }

  void dispose() {
    _client.close();
  }
}
