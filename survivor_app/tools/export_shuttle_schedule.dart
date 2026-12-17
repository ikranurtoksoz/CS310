import 'dart:convert';
import 'dart:io';

import 'package:survivor_app/services/shuttle_html_service.dart';
import 'package:survivor_app/services/shuttle_schedule_parser.dart';

Future<void> main() async {
  final service = ShuttleHtmlService();

  try {
    final html = await service.fetchScheduleHtml();
    final routes = ShuttleScheduleParser.parse(html);

    const campus = 'Sabanci University';

    final documents = <String, Map<String, dynamic>>{};

    for (final route in routes) {
      final match = RegExp(r'^shuttle-route-(\d+)-').firstMatch(route.id);

      if (match == null) {
        throw FormatException('Invalid shuttle route ID: ${route.id}');
      }

      final id = 'shuttle-${match.group(1)}';

      final outbound = route.origin == campus;

      final location = outbound ? route.destination : route.origin;

      final document = documents.putIfAbsent(
        id,
        () => <String, dynamic>{
          'name': route.name,
          'type': 'Shuttle',
          'origin': campus,
          'destination': location,
          'studentFare': null,
          'fullFare': null,
          'source': 'sabanci_official_website',
          'sourceUrl': ShuttleHtmlService.scheduleUrl,
          'departures': <String, dynamic>{
            'weekday': <String, dynamic>{'out': <String>[], 'back': <String>[]},
            'saturday': <String, dynamic>{
              'out': <String>[],
              'back': <String>[],
            },
            'sunday': <String, dynamic>{'out': <String>[], 'back': <String>[]},
          },
        },
      );

      final departures = document['departures'] as Map<String, dynamic>;

      final day = route.dayType.toLowerCase();

      final daySchedule = departures[day] as Map<String, dynamic>;

      final direction = outbound ? 'out' : 'back';

      daySchedule[direction] = route.departureTimes.toSet().toList()..sort();
    }

    if (documents.isEmpty) {
      throw StateError('No shuttle documents generated.');
    }

    final output = File('tools/shuttle_live_seed.json');

    await output.writeAsString(
      const JsonEncoder.withIndent('  ').convert(documents),
    );

    stdout.writeln('Generated ${documents.length} shuttle documents.');

    stdout.writeln('Schedule groups: ${routes.length}');

    final total = routes.fold<int>(
      0,
      (sum, route) => sum + route.departureTimes.length,
    );

    stdout.writeln('Total departures: $total');
    stdout.writeln('Output: ${output.path}');

    for (final entry in documents.entries) {
      stdout.writeln('${entry.key}: ${entry.value['name']}');
    }
  } finally {
    service.dispose();
  }
}
