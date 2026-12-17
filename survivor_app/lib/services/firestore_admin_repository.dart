import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/admin_entry.dart';
import '../models/menu_document.dart';
import '../models/route_document.dart';
import 'admin_repository.dart';

/// Admin CRUD for both collections:
///
///   menus/{mealId}  one document per dish (see menu_document.dart)
///   routes/{routeId}.departures.{weekday|saturday|sunday}.{out|back} = [HH:mm]
///
/// The timetable form edits one departure at a time, so each operation changes
/// a single time inside that array (fares and other fields are left untouched).
class FirestoreAdminRepository implements AdminRepository {
  FirestoreAdminRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _menus =>
      _db.collection('menus');

  CollectionReference<Map<String, dynamic>> get _routes =>
      _db.collection('routes');

  @override
  Future<List<AdminEntry>> fetchAll() async {
    final snap = await _routes.get();
    final entries = <AdminEntry>[];
    final now = DateTime.now();
    for (final doc in (await _menus.get()).docs) {
      final menu = menuFromDoc(doc.id, doc.data(), now);
      if (menu != null) entries.add(menu);
    }
    for (final doc in snap.docs) {
      final route = RouteDocument.fromMap(doc.id, doc.data());
      if (route == null) continue;
      entries.addAll(_toEntries(route));
    }
    return entries;
  }

  @override
  Future<List<RouteOption>> fetchRoutes() async {
    final snap = await _routes.get();
    final options = <RouteOption>[];
    for (final doc in snap.docs) {
      final r = RouteDocument.fromMap(doc.id, doc.data());
      if (r == null) continue;
      options.add(
        RouteOption(
          id: r.id,
          name: r.name,
          type: r.type,
          origin: r.origin,
          destination: r.destination,
          studentFare: r.studentFare,
          fullFare: r.fullFare,
        ),
      );
    }
    options.sort((a, b) => a.name.compareTo(b.name));
    return options;
  }

  @override
  Future<void> save(AdminEntry entry) {
    return switch (entry) {
      MenuEntry() => _saveMenu(entry),
      TimetableEntry() => _saveTimetable(entry),
    };
  }

  @override
  Future<void> delete(String id, {String updatedBy = 'unknown'}) {
    final slot = TimeSlot.tryParse(id);
    if (slot == null) return _menus.doc(id).delete();
    return _db.runTransaction((tx) async {
      final ref = _routes.doc(slot.routeId);
      final route = await _read(tx, ref);
      if (route == null) return; // already gone
      _write(tx, ref, route.withoutTime(slot), updatedBy: updatedBy);
    });
  }

  Future<void> _saveMenu(MenuEntry e) {
    final ref = _menus.doc(e.id);
    return _db.runTransaction((tx) async {
      final existing = (await tx.get(ref)).data();
      tx.set(ref, {
        ...menuToDoc(e, existing),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }

  /// Adds the departure, or moves it when the admin edited an existing one
  /// (its id then holds the old route/day/direction/time).
  Future<void> _saveTimetable(TimetableEntry e) async {
    if (!isValidTime(e.time)) {
      throw ArgumentError('Time must be HH:mm, got "${e.time}"');
    }
    final target = await _routeRef(e);
    final old = TimeSlot.tryParse(e.id);

    await _db.runTransaction((tx) async {
      // All reads first, then writes.
      final route = await _read(tx, target);
      if (route == null) {
        throw StateError('Route "${e.routeName}" not found in routes');
      }
      final slot = TimeSlot(target.id, e.dayKey, e.directionKey, e.time);
      final oldRef = old == null ? null : _routes.doc(old.routeId);
      final sameDoc = oldRef?.id == target.id || oldRef == null;
      final oldRoute = sameDoc ? null : await _read(tx, oldRef);

      var next = route;
      if (old != null && sameDoc) next = next.withoutTime(old);
      next = next.withTime(slot);
      _write(tx, target, next, updatedBy: e.updatedBy);

      if (oldRoute != null && oldRef != null && old != null) {
        _write(tx, oldRef, oldRoute.withoutTime(old), updatedBy: e.updatedBy);
      }
    });
  }

  /// Uses the entry's routeId, or finds the route by name + type.
  Future<DocumentReference<Map<String, dynamic>>> _routeRef(
    TimetableEntry e,
  ) async {
    if (e.routeId.isNotEmpty) return _routes.doc(e.routeId);
    final found = await _routes
        .where('name', isEqualTo: e.routeName)
        .where('type', isEqualTo: e.transportType)
        .limit(1)
        .get();
    if (found.docs.isEmpty) {
      throw StateError('Route "${e.routeName}" not found in routes');
    }
    return found.docs.first.reference;
  }

  Future<RouteDocument?> _read(
    Transaction tx,
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    final snap = await tx.get(ref);
    final data = snap.data();
    return data == null ? null : RouteDocument.fromMap(snap.id, data);
  }

  void _write(
    Transaction tx,
    DocumentReference<Map<String, dynamic>> ref,
    RouteDocument route, {
    required String updatedBy,
  }) {
    tx.update(ref, {
      'departures': route.departuresMap(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': updatedBy,
    });
  }

  Iterable<TimetableEntry> _toEntries(RouteDocument r) sync* {
    final dayTypeOf = {for (final d in dayKeys.entries) d.value: d.key};
    for (final slot in r.slots()) {
      final outbound = slot.direction == 'out';
      yield TimetableEntry(
        id: slot.id,
        routeId: r.id,
        routeName: r.name,
        transportType: r.type,
        // `out` runs origin -> destination, `back` the other way round.
        origin: outbound ? r.origin : r.destination,
        destination: outbound ? r.destination : r.origin,
        dayType: dayTypeOf[slot.day]!,
        time: slot.time,
        outbound: outbound,
        updatedAt: r.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
        updatedBy: r.updatedBy ?? 'unknown',
      );
    }
  }
}
