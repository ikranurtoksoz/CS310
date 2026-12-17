import '../models/route.dart';
import '../utils/transport_day.dart';

class Km18ScheduleMapper {
  Km18ScheduleMapper._();

  static const String university = 'Sabanci University';
  static const String metro = 'Kurtkoy Mahallesi Metro';

  static final RegExp _validTime = RegExp(r'^([01][0-9]|2[0-3]):[0-5][0-9]$');

  static List<TransportRoute> map(
    List<Map<String, dynamic>> records, {
    double? studentFare,
    double? fullFare,
  }) {
    final grouped = <String, Set<String>>{};

    for (final record in records) {
      if (record['route_code'] != 'KM18') continue;
      if (record['service_type'] != 'Normal') continue;

      final variant = record['route_variant'];
      final direction = record['direction'];

      final isOutbound = variant == 'KM18_G_D0' && direction == 'G';

      final isInbound = variant == 'KM18_D_D0' && direction == 'D';

      if (!isOutbound && !isInbound) continue;

      final dayCode = record['day_type'];
      if (dayCode is! String) continue;

      final day = TransportDay.fromIettCode(dayCode);
      if (day == null) continue;

      final time = record['departure_time'];
      if (time is! String || !_validTime.hasMatch(time)) {
        continue;
      }

      final key = '$day|$direction';

      grouped.putIfAbsent(key, () => <String>{}).add(time);
    }

    final routes = <TransportRoute>[];

    for (final day in TransportDay.options) {
      for (final direction in ['G', 'D']) {
        final times = grouped['$day|$direction'];

        if (times == null || times.isEmpty) continue;

        final sortedTimes = times.toList()..sort();
        final outbound = direction == 'G';

        routes.add(
          TransportRoute(
            id: 'km18-${day.toLowerCase()}-${outbound ? 'out' : 'back'}',
            name: 'KM18',
            origin: outbound ? university : metro,
            destination: outbound ? metro : university,
            dayType: day,
            departureTimes: sortedTimes,
            transportType: 'Bus',
            studentFare: studentFare,
            fullFare: fullFare,
          ),
        );
      }
    }

    return routes;
  }
}
