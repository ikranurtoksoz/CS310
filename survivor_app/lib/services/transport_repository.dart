import '../data/mock_transport_data.dart';
import '../models/route.dart';
import 'iett_api_service.dart';
import 'km18_schedule_mapper.dart';
import 'km18_fare_service.dart';

abstract class TransportRepository {
  Stream<List<TransportRoute>> watchAll();
}

class MockTransportRepository implements TransportRepository {
  MockTransportRepository({List<TransportRoute>? routes})
    : _routes = routes ?? mockTransportRoutes;

  final List<TransportRoute> _routes;

  @override
  Stream<List<TransportRoute>> watchAll() {
    return Stream.value(List.of(_routes));
  }
}

class IettTransportRepository implements TransportRepository {
  IettTransportRepository({
    IettApiService? apiService,
    this.fareService,
    this.fallbackRepository,
  }) : _apiService = apiService ?? IettApiService(),
       _ownsService = apiService == null;

  final IettApiService _apiService;
  final bool _ownsService;
  final Km18FareService? fareService;
  final TransportRepository? fallbackRepository;

  bool _usingFallback = false;

  bool get isFromCache => _apiService.scheduleFromCache || _usingFallback;

  @override
  Stream<List<TransportRoute>> watchAll() async* {
    _usingFallback = false;

    try {
      final records = await _apiService.fetchKm18Schedule();
      final fares = await fareService?.fetchFares();

      yield Km18ScheduleMapper.map(
        records,
        studentFare: fares?.student,
        fullFare: fares?.full,
      );
    } catch (_) {
      final fallback = fallbackRepository;

      if (fallback == null) rethrow;

      try {
        final routes = await fallback
            .watchAll()
            .timeout(const Duration(seconds: 5))
            .firstWhere(
              (routes) => routes.any((route) => route.name == 'KM18'),
            );

        _usingFallback = true;

        yield routes.where((route) => route.name == 'KM18').toList();

        return;
      } catch (_) {
        // No valid fallback data is available.
      }

      rethrow;
    }
  }

  void dispose() {
    if (_ownsService) {
      _apiService.dispose();
    }
  }
}

TransportRepository transportRepository = MockTransportRepository();
