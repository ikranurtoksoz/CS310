import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/mock_transport_data.dart';
import '../models/admin_entry.dart';
import '../models/route_document.dart';

/// Create / read / update / delete for admin-entered menu and timetable data.
/// A Firestore implementation replaces the local one after Firebase setup.
abstract class AdminRepository {
  Future<List<AdminEntry>> fetchAll();

  /// Routes the timetable form can choose from.
  Future<List<RouteOption>> fetchRoutes();

  /// Creates the entry, or replaces the one with the same id.
  Future<void> save(AdminEntry entry);

  /// [updatedBy] is the admin's email, recorded on the changed document.
  Future<void> delete(String id, {String updatedBy = 'unknown'});
}

class LocalAdminRepository implements AdminRepository {
  static const _key = 'admin_entries';

  @override
  Future<List<AdminEntry>> fetchAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    final entries = <AdminEntry>[];
    for (final item in jsonDecode(raw) as List) {
      if (item is! Map<String, dynamic>) continue;
      final entry = item['kind'] == 'timetable'
          ? TimetableEntry.fromMap(item)
          : MenuEntry.fromMap(item);
      if (entry != null) entries.add(entry);
    }
    return entries;
  }

  /// Demo routes until Firestore `routes` is connected.
  @override
  Future<List<RouteOption>> fetchRoutes() async => [
    for (final r in mockTransportRoutes)
      if (r.origin == TimetableEntry.campus)
        RouteOption(
          id: '',
          name: r.name,
          type: r.transportType,
          origin: r.origin,
          destination: r.destination,
        ),
  ];

  @override
  Future<void> save(AdminEntry entry) async {
    final entries = await fetchAll();
    entries.removeWhere((e) => e.id == entry.id);
    await _write([...entries, entry]);
  }

  @override
  Future<void> delete(String id, {String updatedBy = 'unknown'}) async {
    final entries = await fetchAll();
    await _write(entries.where((e) => e.id != id).toList());
  }

  Future<void> _write(List<AdminEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(
      _key,
      jsonEncode([
        for (final e in entries)
          {...e.toMap(), 'kind': e is TimetableEntry ? 'timetable' : 'menu'},
      ]),
    );
    if (!ok) throw Exception('Could not save');
  }
}
