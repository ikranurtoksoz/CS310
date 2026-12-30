import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/transport_announcement.dart';

class IettApiService {
  final http.Client _client;

  IettApiService({http.Client? client}) : _client = client ?? http.Client();

  static const String _baseUrl = 'https://iettapi.pcislocked.net/v1';

  static const String scheduleCacheKey = 'km18.schedule.cache.v1';
  static const String announcementCacheKey = 'km18.announcements.cache.v1';

  bool scheduleFromCache = false;
  bool announcementsFromCache = false;

  Future<List<Map<String, dynamic>>> fetchKm18Schedule() {
    return _fetchWithCache(
      endpoint: 'schedule',
      cacheKey: scheduleCacheKey,
      parse: _decodeRecords,
      onCacheStatus: (cached) => scheduleFromCache = cached,
    );
  }

  Future<List<TransportAnnouncement>> fetchKm18Announcements() {
    return _fetchWithCache(
      endpoint: 'announcements',
      cacheKey: announcementCacheKey,
      parse: (body) =>
          _decodeRecords(body).map(TransportAnnouncement.fromJson).toList(),
      onCacheStatus: (cached) => announcementsFromCache = cached,
    );
  }

  List<Map<String, dynamic>> _decodeRecords(String body) {
    final decoded = jsonDecode(body);

    if (decoded is! List) {
      throw const FormatException('Invalid KM18 response');
    }

    return decoded.map<Map<String, dynamic>>((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid KM18 record');
      }
      return item;
    }).toList();
  }

  Future<T> _fetchWithCache<T>({
    required String endpoint,
    required String cacheKey,
    required T Function(String) parse,
    required void Function(bool) onCacheStatus,
  }) async {
    onCacheStatus(false);

    try {
      final response = await _client
          .get(Uri.parse('$_baseUrl/routes/KM18/$endpoint'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        throw Exception(
          'Failed to load KM18 $endpoint: ${response.statusCode}',
        );
      }

      final body = utf8.decode(response.bodyBytes);
      final result = parse(body);

      await _saveCache(cacheKey, body);

      return result;
    } catch (_) {
      final cached = await _readCache(cacheKey);

      if (cached != null) {
        try {
          final result = parse(cached);
          onCacheStatus(true);
          return result;
        } catch (_) {
          // Invalid cached data must not crash the app.
        }
      }

      rethrow;
    }
  }

  Future<void> _saveCache(String key, String body) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, body);
    } catch (_) {
      // A cache failure should not prevent showing fresh data.
    }
  }

  Future<String?> _readCache(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    _client.close();
  }
}
