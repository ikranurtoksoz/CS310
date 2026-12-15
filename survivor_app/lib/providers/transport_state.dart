import '../services/firestore_transport_repository.dart';
import '../services/transport_repository.dart';
import 'transport_provider.dart';

class TransportState {
  TransportState({
    TransportRepository? busRepository,
    TransportRepository? shuttleRepository,
  }) {
    _ownedBusRepository = busRepository == null
        ? IettTransportRepository()
        : null;

    bus = TransportProvider(repository: busRepository ?? _ownedBusRepository!);

    shuttle = TransportProvider(
      repository:
          shuttleRepository ??
          FirestoreTransportRepository(transportType: 'Shuttle'),
    );
  }

  IettTransportRepository? _ownedBusRepository;

  late final TransportProvider bus;
  late final TransportProvider shuttle;

  void load() {
    bus.loadRoutes();
    shuttle.loadRoutes();
  }

  void dispose() {
    bus.dispose();
    shuttle.dispose();
    _ownedBusRepository?.dispose();
  }
}
