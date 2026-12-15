import '../models/route.dart';

class FirestoreTransportMapper {
  FirestoreTransportMapper._();

  static final RegExp _validTime = RegExp(r'^([01][0-9]|2[0-3]):[0-5][0-9]$');

  static List<TransportRoute> map(
    String documentId,
    Map<String, dynamic> data,
  ) {
    final name = data['name'];
    final type = data['type'];
    final origin = data['origin'];
    final destination = data['destination'];
    final departures = data['departures'];

    if (name is! String ||
        type is! String ||
        origin is! String ||
        destination is! String ||
        departures is! Map) {
      throw FormatException('Invalid transport document: $documentId');
    }

    final routes = <TransportRoute>[];

    const days = {
      'weekday': 'Weekday',
      'saturday': 'Saturday',
      'sunday': 'Sunday',
    };

    for (final day in days.entries) {
      final schedule =
          departures[day.key] ??
          (day.key != 'weekday' ? departures['weekend'] : null);

      if (schedule is! Map) continue;

      for (final direction in ['out', 'back']) {
        final rawTimes = schedule[direction];

        if (rawTimes is! List) continue;

        final times =
            rawTimes
                .whereType<String>()
                .where(_validTime.hasMatch)
                .toSet()
                .toList()
              ..sort();

        if (times.isEmpty) continue;

        final outbound = direction == 'out';

        routes.add(
          TransportRoute(
            id: '$documentId-${day.key}-$direction',
            name: name,
            origin: outbound ? origin : destination,
            destination: outbound ? destination : origin,
            dayType: day.value,
            departureTimes: times,
            transportType: type,
            studentFare: _readFare(data['studentFare']),
            fullFare: _readFare(data['fullFare']),
          ),
        );
      }
    }

    return routes;
  }

  static double? _readFare(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}
