import 'meal.dart';
import 'route_document.dart';

/// A record created from the Admin form. Field names follow the planned
/// Firestore `menus` / `routes` schema.
sealed class AdminEntry {
  const AdminEntry({
    required this.id,
    required this.updatedAt,
    required this.updatedBy,
  });

  final String id;
  final DateTime updatedAt;
  final String updatedBy;

  String get title;
  String get subtitle;
  Map<String, dynamic> toMap();
}

String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v) : null;

class MenuEntry extends AdminEntry {
  const MenuEntry({
    required super.id,
    required this.location,
    required this.date,
    required this.category,
    required this.name,
    required this.priceTl,
    required super.updatedAt,
    required super.updatedBy,
  });

  final DiningLocation location;
  final DateTime date;
  final String category;
  final String name;
  final double priceTl;

  /// Returns null for a record that is missing essential fields.
  static MenuEntry? fromMap(Map<String, dynamic> map) {
    final id = _text(map['id']);
    final name = _text(map['name']);
    final date = _time(map['date']);
    final price = map['priceTl'];
    final location = DiningLocation.values.asNameMap()[map['location']];
    if (id == null ||
        name == null ||
        date == null ||
        location == null ||
        price is! num ||
        price < 0) {
      return null;
    }
    return MenuEntry(
      id: id,
      location: location,
      date: date,
      category: _text(map['category']) ?? 'Ana Yemek',
      name: name,
      priceTl: price.toDouble(),
      updatedAt: _time(map['updatedAt']) ?? date,
      updatedBy: _text(map['updatedBy']) ?? 'unknown',
    );
  }

  @override
  Map<String, dynamic> toMap() => {
    'id': id,
    'location': location.name,
    'date': date.toIso8601String(),
    'category': category,
    'name': name,
    'priceTl': priceTl,
    'updatedAt': updatedAt.toIso8601String(),
    'updatedBy': updatedBy,
  };

  bool isOn(DateTime d) =>
      date.year == d.year && date.month == d.month && date.day == d.day;

  Meal toMeal() => Meal(
    id: id,
    name: name,
    category: category,
    location: location,
    priceTl: priceTl,
  );

  @override
  String get title => '$name · ${location.label}';

  @override
  String get subtitle =>
      '${priceTl.toStringAsFixed(priceTl % 1 == 0 ? 0 : 2)} TL · '
      '${date.day}.${date.month}.${date.year}';
}

/// One departure of a route. Stored inside `routes/{routeId}.departures`
/// (see route_document.dart); the admin form edits one departure at a time.
class TimetableEntry extends AdminEntry {
  const TimetableEntry({
    required super.id,
    required this.routeName,
    required this.transportType,
    required this.origin,
    required this.destination,
    required this.dayType,
    required this.time,
    required this.outbound,
    this.routeId = '',
    required super.updatedAt,
    required super.updatedBy,
  });

  static const campus = 'Sabanci University';
  static const dayTypes = ['Weekday', 'Saturday', 'Sunday'];

  final String routeName;
  final String transportType;
  final String origin;
  final String destination;
  final String dayType; // Weekday | Saturday | Sunday
  final String time; // "HH:mm"
  final bool outbound; // true: leaves the campus (`out`), false: `back`
  final String routeId; // routes/{routeId}; empty = look up by name + type

  String get dayKey => dayKeys[dayType] ?? 'weekday';
  String get directionKey => outbound ? 'out' : 'back';

  static TimetableEntry? fromMap(Map<String, dynamic> map) {
    final id = _text(map['id']);
    final routeName = _text(map['routeName']);
    final origin = _text(map['origin']);
    final destination = _text(map['destination']);
    final time = _text(map['time']);
    if (id == null ||
        routeName == null ||
        origin == null ||
        destination == null ||
        time == null ||
        !isValidTime(time)) {
      return null;
    }
    final day = map['dayType'];
    return TimetableEntry(
      id: id,
      routeName: routeName,
      transportType: _text(map['transportType']) ?? 'Shuttle',
      origin: origin,
      destination: destination,
      // Old local data used a single "Weekend"; it is read as Saturday.
      dayType: dayTypes.contains(day)
          ? day as String
          : (day == 'Weekend' ? 'Saturday' : 'Weekday'),
      time: time,
      outbound: map['outbound'] is bool
          ? map['outbound'] as bool
          : origin == campus,
      routeId: _text(map['routeId']) ?? '',
      updatedAt: _time(map['updatedAt']) ?? DateTime(2026),
      updatedBy: _text(map['updatedBy']) ?? 'unknown',
    );
  }

  @override
  Map<String, dynamic> toMap() => {
    'id': id,
    'routeId': routeId,
    'routeName': routeName,
    'transportType': transportType,
    'origin': origin,
    'destination': destination,
    'dayType': dayType,
    'time': time,
    'outbound': outbound,
    'updatedAt': updatedAt.toIso8601String(),
    'updatedBy': updatedBy,
  };

  @override
  String get title => '$routeName · $time';

  @override
  String get subtitle => '$origin → $destination · $dayType';
}
