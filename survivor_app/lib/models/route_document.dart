/// One `routes/{routeId}` Firestore document.
///
/// routes/{routeId}
///   name, type (Shuttle / Bus), origin, destination,
///   studentFare?, fullFare?,
///   departures: { weekday|saturday|sunday: { out: [HH:mm], back: [HH:mm] } },
///   updatedAt, updatedBy
///
/// `out` leaves the campus, `back` returns to it. The admin form works on one
/// trip at a time ([TimeSlot]); this class applies a trip to the document.
library;

const dayKeys = {
  'Weekday': 'weekday',
  'Saturday': 'saturday',
  'Sunday': 'sunday',
};
const directionKeys = ['out', 'back'];

final _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

bool isValidTime(String t) => _hhmm.hasMatch(t);

/// Where a single departure lives inside a route document.
class TimeSlot {
  const TimeSlot(this.routeId, this.day, this.direction, this.time);

  final String routeId;
  final String day; // weekday | saturday | sunday
  final String direction; // out | back
  final String time; // HH:mm

  /// Stable id used by the admin list: `routeId|day|direction|time`.
  String get id => '$routeId|$day|$direction|$time';

  /// Returns null when [id] is not a slot id (e.g. a menu entry id).
  static TimeSlot? tryParse(String id) {
    final parts = id.split('|');
    if (parts.length < 4) return null;
    final time = parts[parts.length - 1];
    final direction = parts[parts.length - 2];
    final day = parts[parts.length - 3];
    final routeId = parts.sublist(0, parts.length - 3).join('|');
    if (routeId.isEmpty ||
        !dayKeys.containsValue(day) ||
        !directionKeys.contains(direction) ||
        !isValidTime(time)) {
      return null;
    }
    return TimeSlot(routeId, day, direction, time);
  }
}

class RouteDocument {
  const RouteDocument({
    required this.id,
    required this.name,
    required this.type,
    required this.origin,
    required this.destination,
    required this.departures,
    this.studentFare,
    this.fullFare,
    this.updatedAt,
    this.updatedBy,
  });

  final String id;
  final String name;
  final String type;
  final String origin;
  final String destination;
  final double? studentFare;
  final double? fullFare;
  final DateTime? updatedAt;
  final String? updatedBy;

  /// day -> direction -> times. Always holds all 3 days x 2 directions.
  final Map<String, Map<String, List<String>>> departures;

  static Map<String, Map<String, List<String>>> _empty() => {
    for (final d in dayKeys.values)
      d: {for (final k in directionKeys) k: <String>[]},
  };

  /// Returns null when the document lacks name/origin/destination.
  static RouteDocument? fromMap(String id, Map<String, dynamic> map) {
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
    final name = text(map['name']);
    final origin = text(map['origin']);
    final destination = text(map['destination']);
    if (name == null || origin == null || destination == null) return null;

    final departures = _empty();
    final raw = map['departures'];
    if (raw is Map) {
      for (final day in dayKeys.values) {
        final dayMap = raw[day];
        if (dayMap is! Map) continue;
        for (final dir in directionKeys) {
          final list = dayMap[dir];
          if (list is! List) continue;
          departures[day]![dir] = [
            for (final t in list)
              if (t is String && isValidTime(t)) t,
          ];
        }
      }
    }
    return RouteDocument(
      id: id,
      name: name,
      type: text(map['type']) ?? 'Shuttle',
      origin: origin,
      destination: destination,
      studentFare: map['studentFare'] is num
          ? (map['studentFare'] as num).toDouble()
          : null,
      fullFare: map['fullFare'] is num
          ? (map['fullFare'] as num).toDouble()
          : null,
      departures: departures,
      updatedAt: _toDate(map['updatedAt']),
      updatedBy: text(map['updatedBy']),
    );
  }

  /// The `departures` field exactly as stored in Firestore.
  Map<String, dynamic> departuresMap() => {
    for (final d in departures.entries)
      d.key: {for (final k in d.value.entries) k.key: List<String>.of(k.value)},
  };

  RouteDocument _with(Map<String, Map<String, List<String>>> next) =>
      RouteDocument(
        id: id,
        name: name,
        type: type,
        origin: origin,
        destination: destination,
        studentFare: studentFare,
        fullFare: fullFare,
        departures: next,
        updatedAt: updatedAt,
        updatedBy: updatedBy,
      );

  Map<String, Map<String, List<String>>> _copy() => {
    for (final d in departures.entries)
      d.key: {for (final k in d.value.entries) k.key: List<String>.of(k.value)},
  };

  /// Adds the time (no duplicates). Keeps the list sorted if it already was,
  /// otherwise appends, so after-midnight trips are not reordered.
  RouteDocument withTime(TimeSlot slot) {
    if (!isValidTime(slot.time)) {
      throw ArgumentError('Time must be HH:mm, got "${slot.time}"');
    }
    final next = _copy();
    final list = next[slot.day]![slot.direction]!;
    if (list.contains(slot.time)) return _with(next);
    final sorted = [...list]..sort();
    final wasSorted = _sameOrder(list, sorted);
    list.add(slot.time);
    if (wasSorted) list.sort();
    return _with(next);
  }

  RouteDocument withoutTime(TimeSlot slot) {
    final next = _copy();
    next[slot.day]![slot.direction]!.remove(slot.time);
    return _with(next);
  }

  /// One [TimeSlot] per departure, in stored order.
  Iterable<TimeSlot> slots() sync* {
    for (final d in departures.entries) {
      for (final k in d.value.entries) {
        for (final t in k.value) {
          yield TimeSlot(id, d.key, k.key, t);
        }
      }
    }
  }
}

bool _sameOrder(List<String> a, List<String> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Accepts DateTime, ISO string, or a Firestore Timestamp (duck-typed so this
/// file needs no Firebase import).
DateTime? _toDate(Object? v) {
  if (v is DateTime) return v;
  if (v is String) return DateTime.tryParse(v);
  if (v == null) return null;
  try {
    final d = (v as dynamic).toDate();
    return d is DateTime ? d : null;
  } catch (_) {
    return null;
  }
}

/// A route the admin form can pick: just enough to build a timetable entry.
class RouteOption {
  const RouteOption({
    required this.id,
    required this.name,
    required this.type,
    required this.origin,
    required this.destination,
    this.studentFare,
    this.fullFare,
  });

  final double? studentFare;
  final double? fullFare;
  final String id; // routes/{routeId}; empty = look up by name + type
  final String name;
  final String type;
  final String origin;
  final String destination;
}
