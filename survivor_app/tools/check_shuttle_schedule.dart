import 'package:survivor_app/services/shuttle_html_service.dart';
import 'package:survivor_app/services/shuttle_schedule_parser.dart';

Future<void> main() async {
  final service = ShuttleHtmlService();

  try {
    final html = await service.fetchScheduleHtml();

    final routes = ShuttleScheduleParser.parse(html);

    final names = routes.map((r) => r.name).toSet();

    final totalDepartures = routes.fold<int>(
      0,
      (sum, route) => sum + route.departureTimes.length,
    );

    print('========== SHUTTLE SUMMARY ==========');
    print('Unique shuttle lines: ${names.length}');
    print('Schedule groups: ${routes.length}');
    print('Total departures: $totalDepartures');

    for (final name in names) {
      print('\n========== $name ==========');

      for (final route in routes.where((r) => r.name == name)) {
        print('Day: ${route.dayType}');
        print('From: ${route.origin}');
        print('To: ${route.destination}');
        print('Times: ${route.departureTimes.join(", ")}');
        print('------------------------------------');
      }
    }
  } finally {
    service.dispose();
  }
}
