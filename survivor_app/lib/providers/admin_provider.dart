import 'package:flutter/foundation.dart';

import '../models/admin_entry.dart';
import '../models/route_document.dart';
import '../models/user_profile.dart';
import '../services/admin_repository.dart';

/// Shared list of admin-entered records, read by the Admin screen and Home.
class AdminProvider extends ChangeNotifier {
  AdminProvider(this._repository) {
    load();
  }

  final AdminRepository _repository;

  List<AdminEntry> _entries = [];
  List<RouteOption> _routes = [];
  bool _loading = true;
  String? _error;

  /// Newest edit first.
  List<AdminEntry> get entries => List.unmodifiable(_entries);
  List<RouteOption> get routes => List.unmodifiable(_routes);
  bool get loading => _loading;
  String? get error => _error;

  Iterable<MenuEntry> get menus => _entries.whereType<MenuEntry>();
  Iterable<TimetableEntry> get timetable =>
      _entries.whereType<TimetableEntry>();

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      await _refresh();
    } catch (_) {
      _error = 'Could not load entries';
    }
    _loading = false;
    notifyListeners();
  }

  /// Returns false when [editor] is not an admin or the write fails.
  Future<bool> save(AdminEntry entry, UserProfile? editor) =>
      _write(editor, () => _repository.save(entry));

  Future<bool> delete(String id, UserProfile? editor) => _write(
    editor,
    () => _repository.delete(id, updatedBy: editor?.email ?? ''),
  );

  Future<bool> _write(
    UserProfile? editor,
    Future<void> Function() action,
  ) async {
    // Client-side guard only; Firestore rules must enforce this server-side.
    if (editor == null || !editor.isAdmin) return false;
    try {
      await action();
      await _refresh();
    } catch (_) {
      return false;
    }
    notifyListeners();
    return true;
  }

  Future<void> _refresh() async {
    _routes = await _repository.fetchRoutes();
    _entries = await _repository.fetchAll()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }
}
