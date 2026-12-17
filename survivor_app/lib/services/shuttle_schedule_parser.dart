import 'package:html/parser.dart' as html_parser;

import '../models/route.dart';
import '../utils/transport_day.dart';

class ShuttleScheduleParser {
  ShuttleScheduleParser._();

  static final RegExp _timePattern = RegExp(
    r'\b([01][0-9]|2[0-3]):[0-5][0-9]\b',
  );

  static String _normalizeLocation(String value) {
    final cleaned = value.replaceAll(RegExp(r'\s+'), ' ').trim();

    if (cleaned == 'Kamp\u00fcs') {
      return 'Sabanci University';
    }

    return cleaned;
  }

  static String? _parseDay(String? index) {
    switch (index) {
      case '0':
        return TransportDay.weekday;
      case '1':
        return TransportDay.saturday;
      case '2':
        return TransportDay.sunday;
      default:
        return null;
    }
  }

  static List<TransportRoute> parse(String html) {
    final document = html_parser.parse(html);

    final containers = document.querySelectorAll(
      '.campus-content-area[id^="route-"]',
    );

    if (containers.isEmpty) {
      throw const FormatException('Shuttle route containers not found');
    }

    final grouped = <String, TransportRoute>{};

    for (final container in containers) {
      final routeId = container.id;

      final dayContainers = container.querySelectorAll(
        '.tab-content-area .tab-content[data-index]',
      );

      for (final dayContainer in dayContainers) {
        final day = _parseDay(dayContainer.attributes['data-index']);

        if (day == null) continue;

        final schedules = dayContainer.querySelectorAll('.date-list');

        for (final schedule in schedules) {
          final start = schedule.querySelector('.date-list-start .table-title');

          final finish = schedule.querySelector(
            '.date-list-finish .table-title',
          );

          if (start == null || finish == null) continue;

          final origin = _normalizeLocation(start.text);
          final destination = _normalizeLocation(finish.text);

          if (origin.isEmpty || destination.isEmpty) {
            continue;
          }

          const campus = 'Sabanci University';

          final outbound = origin == campus;
          final inbound = destination == campus;

          if (outbound == inbound) continue;

          final location = outbound ? destination : origin;

          final times = <String>{};

          for (final departure in schedule.querySelectorAll('.shuttle-list')) {
            final cleaned = departure.clone(true);

            for (final description in cleaned.querySelectorAll(
              '.shutte-now-text, .desc-content',
            )) {
              description.remove();
            }

            final match = _timePattern.firstMatch(cleaned.text);

            if (match != null) {
              times.add(match.group(0)!);
            }
          }

          if (times.isEmpty) continue;

          final direction = outbound ? 'out' : 'back';

          final id = 'shuttle-$routeId-${day.toLowerCase()}-$direction';

          final previous = grouped[id];

          if (previous != null) {
            if (previous.origin != origin ||
                previous.destination != destination) {
              throw FormatException('Conflicting shuttle locations for $id');
            }

            times.addAll(previous.departureTimes);
          }

          grouped[id] = TransportRoute(
            id: id,
            name: '$location Shuttle',
            origin: origin,
            destination: destination,
            dayType: day,
            departureTimes: times.toList()..sort(),
            transportType: 'Shuttle',
          );
        }
      }
    }

    if (grouped.isEmpty) {
      throw const FormatException('No valid campus shuttle departures found');
    }

    return grouped.values.toList();
  }
}
