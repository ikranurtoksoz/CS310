import '../data/mock_transport_data.dart';
import '../models/route.dart';
import 'iett_api_service.dart';
import 'km18_schedule_mapper.dart';
import 'km18_fare_service.dart';

/// Common interface for transport data sources.
abstract class TransportRepository {
  Stream<List<TransportRoute>> watchAll();
}

/// In-memory repository for development and testing.
class MockTransportRepository implements TransportRepository {
  MockTransportRepository({List<TransportRoute>? routes})
    : _routes = routes ?? mockTransportRoutes;

  final List<TransportRoute> _routes;

  @override
  Stream<List<TransportRoute>> watchAll() {
    return Stream.value(List.of(_routes));
  }
}

/// Repository providing KM18 schedules from the IETT API.
class IettTransportRepository implements TransportRepository {
  IettTransportRepository({IettApiService? apiService, this.fareService})
    : _apiService = apiService ?? IettApiService(),
      _ownsService = apiService == null;

  final IettApiService _apiService;
  final bool _ownsService;
  final Km18FareService? fareService;

  bool get isFromCache => _apiService.scheduleFromCache;

  @override
  Stream<List<TransportRoute>> watchAll() async* {
    final records = await _apiService.fetchKm18Schedule();
    final fares = await fareService?.fetchFares();

    yield Km18ScheduleMapper.map(
      records,
      studentFare: fares?.student,
      fullFare: fares?.full,
    );
  }

  void dispose() {
    if (_ownsService) {
      _apiService.dispose();
    }
  }
}

/// Default repository until backend integration is complete.
TransportRepository transportRepository = MockTransportRepository();
