/// Mapping between the admin's [MenuEntry] and a `menus/{mealId}` document.
///
/// The collection is weekly (`weekdays` 1-7) while the admin form picks a date,
/// so the date's weekday is what gets stored.
library;

import 'admin_entry.dart';
import 'meal.dart';

/// Returns null for a document without a name or a known location.
MenuEntry? menuFromDoc(String id, Map<String, dynamic> data, DateTime today) {
  final name = data['name'];
  final location = DiningLocation.values.asNameMap()[data['location']];
  if (name is! String || name.trim().isEmpty || location == null) return null;

  final weekdays = _weekdays(data);
  var date = data['date'] is String
      ? DateTime.tryParse(data['date'] as String)
      : null;
  if (date == null) {
    // Seeded dishes have no date: use the next day they are served.
    date = DateTime(today.year, today.month, today.day);
    for (var i = 0; i < 7; i++) {
      final d = DateTime(today.year, today.month, today.day + i);
      if (weekdays == null || weekdays.contains(d.weekday)) {
        date = d;
        break;
      }
    }
  }

  return MenuEntry(
    id: id,
    location: location,
    date: date!,
    category: data['category'] is String
        ? data['category'] as String
        : 'Ana Yemek',
    name: name,
    priceTl: data['priceTl'] is num ? (data['priceTl'] as num).toDouble() : 0,
    updatedAt: _time(data['updatedAt']) ?? DateTime(2026),
    updatedBy: data['updatedBy'] is String
        ? data['updatedBy'] as String
        : 'unknown',
  );
}

/// The fields the admin form owns. Written with merge, so description, kcal,
/// imageUrl etc. of an [existing] document are kept. `updatedAt` is added by
/// the repository.
Map<String, dynamic> menuToDoc(MenuEntry e, Map<String, dynamic>? existing) {
  final old = existing == null ? null : _weekdays(existing);
  return {
    'name': e.name,
    'category': e.category,
    'location': e.location.name,
    'priceTl': e.priceTl,
    'date': e.date.toIso8601String(),
    // Keep a multi-day schedule when the chosen date is one of its days.
    'weekdays': old != null && old.contains(e.date.weekday)
        ? old
        : [e.date.weekday],
    if (existing == null) 'servedToday': true,
    'updatedBy': e.updatedBy,
  };
}

List<int>? _weekdays(Map<String, dynamic> data) {
  final raw = data['weekdays'];
  if (raw is! List) return null;
  return [
    for (final d in raw)
      if (d is num) d.toInt(),
  ];
}

/// DateTime, ISO string or Firestore Timestamp (duck-typed).
DateTime? _time(Object? v) {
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
