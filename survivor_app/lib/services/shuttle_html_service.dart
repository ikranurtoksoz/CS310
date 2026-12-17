import 'dart:convert';

import 'package:http/http.dart' as http;

class ShuttleHtmlService {
  ShuttleHtmlService({http.Client? client})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;

  static const String scheduleUrl =
      'https://www.sabanciuniv.edu/tr/kampus-shuttle-seferleri';

  Future<String> fetchScheduleHtml() async {
    final response = await _client
        .get(Uri.parse(scheduleUrl))
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception(
        'Failed to load shuttle schedule: ${response.statusCode}',
      );
    }

    final html = utf8.decode(response.bodyBytes);

    if (html.trim().isEmpty) {
      throw const FormatException('Empty shuttle schedule response');
    }

    return html;
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
