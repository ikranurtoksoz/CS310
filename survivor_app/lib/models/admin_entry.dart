import 'meal.dart';

/// A record created from the Admin form. Field names follow the planned
/// Firestore `meals` / `routes` schema.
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

class TimetableEntry extends AdminEntry {
  const TimetableEntry({
    required super.id,
    required this.routeName,
    required this.transportType,
    required this.origin,
    required this.destination,
    required this.dayType,
    required this.time,
    required super.updatedAt,
    required super.updatedBy,
  });

  final String routeName;
  final String transportType;
  final String origin;
  final String destination;
  final String dayType;
  final String time; // "HH:mm"

  static final _hhmm = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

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
        !_hhmm.hasMatch(time)) {
      return null;
    }
    return TimetableEntry(
      id: id,
      routeName: routeName,
      transportType: _text(map['transportType']) ?? 'Shuttle',
      origin: origin,
      destination: destination,
      dayType: map['dayType'] == 'Weekend' ? 'Weekend' : 'Weekday',
      time: time,
      updatedAt: _time(map['updatedAt']) ?? DateTime(2026),
      updatedBy: _text(map['updatedBy']) ?? 'unknown',
    );
  }

  @override
  Map<String, dynamic> toMap() => {
    'id': id,
    'routeName': routeName,
    'transportType': transportType,
    'origin': origin,
    'destination': destination,
    'dayType': dayType,
    'time': time,
    'updatedAt': updatedAt.toIso8601String(),
    'updatedBy': updatedBy,
  };

  @override
  String get title => '$routeName · $time';

  @override
  String get subtitle => '$origin → $destination · $dayType';
}
