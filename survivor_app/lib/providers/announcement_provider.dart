import 'package:flutter/foundation.dart';

import '../models/transport_announcement.dart';
import '../services/iett_api_service.dart';

class AnnouncementProvider extends ChangeNotifier {
  AnnouncementProvider({IettApiService? service})
    : _service = service ?? IettApiService(),
      _ownsService = service == null;

  final IettApiService _service;
  final bool _ownsService;

  List<TransportAnnouncement> _announcements = [];

  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _disposed = false;

  String? _error;

  List<TransportAnnouncement> get announcements =>
      List.unmodifiable(_announcements);

  bool get isLoading => _isLoading;

  bool get hasLoaded => _hasLoaded;

  bool get isFromCache => _service.announcementsFromCache;

  String? get error => _error;

  bool get hasError => _error != null;

  bool get isEmpty =>
      _hasLoaded && !_isLoading && !hasError && _announcements.isEmpty;

  Future<void> loadAnnouncements() async {
    if (_disposed || _isLoading) return;

    _isLoading = true;
    _error = null;

    notifyListeners();

    try {
      final result = await _service.fetchKm18Announcements();

      if (_disposed) return;

      _announcements = result;
      _hasLoaded = true;
    } catch (_) {
      if (_disposed) return;

      _announcements = [];
      _error = 'Unable to check KM18 announcements.';
    } finally {
      if (!_disposed) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> refresh() => loadAnnouncements();

  @override
  void dispose() {
    _disposed = true;

    if (_ownsService) {
      _service.dispose();
    }

    super.dispose();
  }
}
