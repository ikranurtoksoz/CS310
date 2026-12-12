import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/route.dart';
import '../services/transport_repository.dart';

class TransportProvider extends ChangeNotifier {
  TransportProvider({required this.repository});

  final TransportRepository repository;

  StreamSubscription<List<TransportRoute>>? _subscription;

  List<TransportRoute> _routes = [];
  bool _isLoading = false;
  String? _error;
  bool _disposed = false;

  List<TransportRoute> get routes => List.unmodifiable(_routes);

  bool get isLoading => _isLoading;

  String? get error => _error;

  bool get hasError => _error != null;

  bool get isEmpty => !_isLoading && !hasError && _routes.isEmpty;

  Future<void> loadRoutes() async {
    if (_disposed || _isLoading) return;

    _isLoading = true;
    _error = null;
    _routes = [];
    notifyListeners();

    try {
      await _subscription?.cancel();

      if (_disposed) return;

      _subscription = repository.watchAll().listen(
        (routes) {
          if (_disposed) return;

          _routes = routes;
          _isLoading = false;
          _error = null;

          notifyListeners();
        },
        onError: (Object error) {
          if (_disposed) return;

          _isLoading = false;
          _error = 'Unable to load departures. Please try again.';
          _routes = [];

          notifyListeners();
        },
        onDone: () {
          if (_disposed || !_isLoading) return;

          _isLoading = false;
          notifyListeners();
        },
      );
    } catch (_) {
      if (_disposed) return;

      _isLoading = false;
      _error = 'Unable to load departures. Please try again.';
      notifyListeners();
    }
  }

  Future<void> refresh() => loadRoutes();

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
