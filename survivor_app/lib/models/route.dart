class TransportRoute {
  final String id;
  final String name;
  final String origin;
  final String destination;
  final String dayType;
  final List<String> departureTimes;
  final String transportType;
  final double? studentFare;
  final double? fullFare;

  const TransportRoute({
    required this.id,
    required this.name,
    required this.origin,
    required this.destination,
    required this.dayType,
    required this.departureTimes,
    required this.transportType,
    this.studentFare,
    this.fullFare,
  });

  // Weekday/weekend and both directions belong to the same route.
  String get routeKey => '$transportType|$name';

  // Converts a data map into a TransportRoute object.
  factory TransportRoute.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final times = map['departureTimes'];

    return TransportRoute(
      id: documentId ?? _readString(map['id']),
      name: _readString(map['name']),
      origin: _readString(map['origin']),
      destination: _readString(map['destination']),
      dayType: _readString(map['dayType']),
      departureTimes: times is List
          ? times.whereType<String>().toList()
          : <String>[],
      transportType: _readString(map['transportType']),
      studentFare: _readDouble(map['studentFare']),
      fullFare: _readDouble(map['fullFare']),
    );
  }

  // Converts a TransportRoute object into a data map.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'origin': origin,
      'destination': destination,
      'dayType': dayType,
      'departureTimes': departureTimes,
      'transportType': transportType,
      'studentFare': studentFare,
      'fullFare': fullFare,
    };
  }

  // Safely handles missing or invalid string fields.
  static String _readString(dynamic value) {
    return value is String ? value : '';
  }

  // Safely converts numeric values into doubles.
  static double? _readDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }

    if (value is String) {
      return double.tryParse(value);
    }

    return null;
  }
}
