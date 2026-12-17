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
  }) {
    _ownedBusRepository = busRepository == null
        ? IettTransportRepository(fareService: Km18FareService())
        : null;

    bus = TransportProvider(repository: busRepository ?? _ownedBusRepository!);

    shuttle = TransportProvider(
      repository:
          shuttleRepository ??
          FirestoreTransportRepository(transportType: 'Shuttle'),
    );

    _ownsAnnouncements = announcementProvider == null;

    announcements = announcementProvider ?? AnnouncementProvider();
  }

  IettTransportRepository? _ownedBusRepository;

  late final TransportProvider bus;
  late final TransportProvider shuttle;
  late final AnnouncementProvider announcements;
  late final bool _ownsAnnouncements;

  void load() {
    bus.loadRoutes();
    shuttle.loadRoutes();
  }

  @override
  String toString() => 'TransportState';

  void dispose() {
    bus.dispose();
    shuttle.dispose();

    if (_ownsAnnouncements) {
      announcements.dispose();
    }

    _ownedBusRepository?.dispose();
  }
}
