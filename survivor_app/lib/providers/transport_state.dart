import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/connectivity_service.dart';
import '../services/firestore_transport_repository.dart';
import '../services/transport_repository.dart';
import '../services/km18_fare_service.dart';
import 'transport_provider.dart';
import 'announcement_provider.dart';

class TransportState {
  TransportState({
    TransportRepository? busRepository,
    TransportRepository? shuttleRepository,
    AnnouncementProvider? announcementProvider,
    Stream<bool>? onlineChanges,
  }) {
    _onlineChanges =
        onlineChanges ?? ConnectivityService.instance.onlineChanges;

    _ownedBusRepository = busRepository == null
        ? IettTransportRepository(
            fareService: Km18FareService(),
            fallbackRepository: FirestoreTransportRepository(
              transportType: 'Bus',
            ),
          )
        : null;

    bus = TransportProvider(repository: busRepository ?? _ownedBusRepository!);

    shuttle = TransportProvider(
      repository:
          shuttleRepository ??
          FirestoreTransportRepository(transportType: 'Shuttle'),
    );

    _ownsAnnouncements = announcementProvider == null;
    announcements = announcementProvider ?? AnnouncementProvider();

    bus.addListener(_refreshBusWhenReady);
    shuttle.addListener(_refreshShuttleWhenReady);
    announcements.addListener(_refreshAnnouncementsWhenReady);
  }

  IettTransportRepository? _ownedBusRepository;

  late final TransportProvider bus;
  late final TransportProvider shuttle;
  late final AnnouncementProvider announcements;
  late final bool _ownsAnnouncements;

  late final Stream<bool> _onlineChanges;
  StreamSubscription<bool>? _connectivitySubscription;

  final ValueNotifier<bool> online = ValueNotifier(true);

  bool get scheduleFromCache {
    final repository = bus.repository;
    return repository is IettTransportRepository && repository.isFromCache;
  }

  bool _disposed = false;
  bool _reloadBus = false;
  bool _reloadShuttle = false;
  bool _reloadAnnouncements = false;

  void load() {
    bus.loadRoutes();
    shuttle.loadRoutes();

    _connectivitySubscription ??= _onlineChanges.distinct().listen(
      _onConnectionChanged,
      onError: (Object error) {},
    );
  }

  void _onConnectionChanged(bool connected) {
    if (_disposed) return;

    final wasOnline = online.value;
    online.value = connected;

    if (!wasOnline && connected) {
      _reloadBus = true;
      _reloadShuttle = true;
      _reloadAnnouncements = true;

      _refreshBusWhenReady();
      _refreshShuttleWhenReady();
      _refreshAnnouncementsWhenReady();
    }
  }

  void _refreshBusWhenReady() {
    if (_disposed || !online.value || !_reloadBus || bus.isLoading) {
      return;
    }
    _reloadBus = false;
    unawaited(bus.refresh());
  }

  void _refreshShuttleWhenReady() {
    if (_disposed || !online.value || !_reloadShuttle || shuttle.isLoading) {
      return;
    }
    _reloadShuttle = false;
    unawaited(shuttle.refresh());
  }

  void _refreshAnnouncementsWhenReady() {
    if (_disposed ||
        !online.value ||
        !_reloadAnnouncements ||
        announcements.isLoading) {
      return;
    }
    _reloadAnnouncements = false;
    unawaited(announcements.refresh());
  }

  @override
  String toString() => 'TransportState';

  void dispose() {
    _disposed = true;
    unawaited(_connectivitySubscription?.cancel());

    bus.removeListener(_refreshBusWhenReady);
    shuttle.removeListener(_refreshShuttleWhenReady);
    announcements.removeListener(_refreshAnnouncementsWhenReady);

    online.dispose();

    bus.dispose();
    shuttle.dispose();

    if (_ownsAnnouncements) {
      announcements.dispose();
    }

    _ownedBusRepository?.dispose();
  }
}
