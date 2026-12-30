import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../models/route.dart';
import '../utils/transport_fare.dart';
import '../providers/transport_provider.dart';
import '../providers/transport_state.dart';
import '../utils/transport_day.dart';
import '../widgets/transport_announcement_card.dart';
import 'route_detail_screen.dart';

class TransportScreen extends StatefulWidget {
  const TransportScreen({super.key, this.transportState});

  final TransportState? transportState;

  @override
  State<TransportScreen> createState() => _TransportScreenState();
}

class _TransportScreenState extends State<TransportScreen> {
  String transportType = 'Bus';
  String dayType = TransportDay.fromDate(DateTime.now());
  String origin = 'All';
  String destination = 'All';
  String afterTime = 'All';

  Timer? _clockTimer;

  late final TransportState _transportState;
  late final bool _ownsTransportState;

  TransportProvider get _busProvider => _transportState.bus;
  TransportProvider get _shuttleProvider => _transportState.shuttle;

  TransportProvider get _provider =>
      transportType == 'Shuttle' ? _shuttleProvider : _busProvider;

  @override
  void initState() {
    super.initState();

    _ownsTransportState = widget.transportState == null;
    _transportState = widget.transportState ?? TransportState();

    _busProvider.addListener(_onBusChanged);
    _shuttleProvider.addListener(_onShuttleChanged);

    if (_ownsTransportState) {
      _transportState.load();
    }

    _transportState.announcements.loadAnnouncements();

    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _onBusChanged() {
    if (transportType == 'Bus') _onTransportChanged();
  }

  void _onShuttleChanged() {
    if (transportType == 'Shuttle') _onTransportChanged();
  }

  void _onTransportChanged() {
    if (!mounted) return;

    setState(() {
      final availableLocations = locations;

      if (!availableLocations.contains(origin)) {
        origin = 'All';
      }

      if (!availableLocations.contains(destination)) {
        destination = 'All';
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();

    _busProvider.removeListener(_onBusChanged);
    _shuttleProvider.removeListener(_onShuttleChanged);

    if (_ownsTransportState) {
      _transportState.dispose();
    }

    super.dispose();
  }

  List<String> get locations =>
      _provider.routes
          .where((r) => r.transportType == transportType)
          .expand((r) => [r.origin, r.destination])
          .toSet()
          .toList()
        ..sort();

  int _minutesOfDay(String time) {
    final parts = time.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  int? _minutesUntil(String time) {
    final now = TimeOfDay.now();

    final difference = _minutesOfDay(time) - (now.hour * 60 + now.minute);

    return difference >= 0 ? difference : null;
  }

  String? _nextDeparture(List<String> times) {
    final future = times.where((time) => _minutesUntil(time) != null).toList()
      ..sort();

    return future.isEmpty ? null : future.first;
  }

  Widget _dropdown(
    String label,
    String selected,
    List<String> options,
    ValueChanged<String> change,
  ) {
    return DropdownButtonFormField<String>(
      key: ValueKey('$label:$selected'),
      initialValue: selected,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: options
          .map((x) => DropdownMenuItem(value: x, child: Text(x)))
          .toList(),
      onChanged: (x) {
        if (x != null) setState(() => change(x));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final options = ['All', ...locations];

    final matches = _provider.routes.where((r) {
      return r.transportType == transportType &&
          TransportDay.matches(r.dayType, dayType) &&
          (origin == 'All' || r.origin == origin) &&
          (destination == 'All' || r.destination == destination) &&
          (afterTime == 'All' ||
              r.departureTimes.any((t) => t.compareTo(afterTime) >= 0));
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Transportation'),
        actions: [
          IconButton(
            tooltip: 'Refresh schedules',
            onPressed: _provider.isLoading
                ? null
                : () {
                    _provider.refresh();

                    if (transportType == 'Bus') {
                      _transportState.announcements.refresh();
                    }
                  },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: _transportState.online,
            builder: (context, online, _) {
              final cached =
                  transportType == 'Bus' && _transportState.scheduleFromCache;

              if (online && !cached) return const SizedBox.shrink();

              return Card(
                color: Color(0xFFFFF3CD),
                child: ListTile(
                  leading: Icon(Icons.cloud_off),
                  title: Text(online ? 'Cached schedule' : 'Offline'),
                  subtitle: Text('Saved transport data may be outdated.'),
                ),
              );
            },
          ),
          const Text(
            'Transport timetable',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'Shuttle', label: Text('Shuttle')),
              ButtonSegment(value: 'Bus', label: Text('KM18')),
            ],
            selected: {transportType},
            onSelectionChanged: (value) => setState(() {
              transportType = value.first;
              origin = 'All';
              destination = 'All';
            }),
          ),

          const SizedBox(height: 16),

          // KM18 service announcements.
          if (transportType == 'Bus') ...[
            TransportAnnouncementCard(provider: _transportState.announcements),
            const SizedBox(height: 16),
          ],

          if (_provider.isLoading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_provider.hasError)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 40),
                  const SizedBox(height: 12),
                  Text(_provider.error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () => _provider.refresh(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            )
          else ...[
            _dropdown('Origin', origin, options, (x) => origin = x),

            const SizedBox(height: 10),

            _dropdown(
              'Destination',
              destination,
              options,
              (x) => destination = x,
            ),

            const SizedBox(height: 10),

            _dropdown(
              'Day type',
              dayType,
              TransportDay.options,
              (x) => dayType = x,
            ),

            const SizedBox(height: 10),

            _dropdown('Departure after', afterTime, const [
              'All',
              '06:00',
              '08:00',
              '10:00',
              '12:00',
              '14:00',
              '16:00',
              '18:00',
              '20:00',
            ], (x) => afterTime = x),

            const SizedBox(height: 20),

            Text(
              'Available routes (${matches.length})',
              style: Theme.of(context).textTheme.titleLarge,
            ),

            const SizedBox(height: 8),

            if (matches.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text('No matching departures.'),
              ),

            for (final route in matches) _routeCard(context, route),

            const SizedBox(height: 12),

            Text(
              transportType == 'Shuttle'
                  ? 'Schedules are stored in Firestore and sourced from the official Sabanci '
                        'University website. Check special departure conditions '
                        'and current term information before travelling.'
                  : 'KM18 schedules are retrieved from a third-party '
                        'transport API. Verify departure times with IETT '
                        'before travelling.',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
          ],
        ],
      ),
    );
  }

  Widget _routeCard(BuildContext context, TransportRoute route) {
    final visibleTimes =
        route.departureTimes
            .where((t) => afterTime == 'All' || t.compareTo(afterTime) >= 0)
            .toList()
          ..sort();

    final isToday = TransportDay.isToday(route.dayType);
    final next = isToday ? _nextDeparture(visibleTimes) : null;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                RouteDetailScreen(route: route, provider: _provider),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    route.transportType == 'Shuttle'
                        ? Icons.airport_shuttle
                        : Icons.directions_bus,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      route.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    formatTransportFare(route),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),

              const SizedBox(height: 6),

              Text('${route.origin} → ${route.destination}'),

              const SizedBox(height: 12),

              const Text(
                'Departure times',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),

              const SizedBox(height: 8),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: visibleTimes.map((time) {
                  final remaining = isToday ? _minutesUntil(time) : null;

                  return _DepartureChip(
                    time: time,
                    isPast: isToday && remaining == null,
                    isNext: isToday && next == time,
                    remaining: remaining,
                  );
                }).toList(),
              ),

              const SizedBox(height: 10),

              if (isToday)
                Text(
                  next == null
                      ? 'No more departures today'
                      : 'Next departure: $next'
                            '${_minutesUntil(next) == 0 ? ' · leaving now' : ' · ${_minutesUntil(next)} min left'}',
                  style: TextStyle(
                    color: next == null
                        ? AppTheme.textSecondary
                        : AppTheme.accentStrong,
                    fontWeight: FontWeight.w600,
                  ),
                )
              else
                Text(
                  '${route.dayType} schedule',
                  style: const TextStyle(color: AppTheme.textSecondary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DepartureChip extends StatelessWidget {
  final String time;
  final bool isPast;
  final bool isNext;
  final int? remaining;

  const _DepartureChip({
    required this.time,
    required this.isPast,
    required this.isNext,
    required this.remaining,
  });

  @override
  Widget build(BuildContext context) {
    final color = isNext
        ? AppTheme.accentStrong
        : isPast
        ? AppTheme.textSecondary
        : Theme.of(context).colorScheme.primary;

    return Opacity(
      opacity: isPast ? 0.35 : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: isNext ? AppTheme.highlight : null,
          border: Border.all(
            color: isNext ? AppTheme.accentStrong : AppTheme.divider,
            width: isNext ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              time,
              style: TextStyle(
                color: color,
                fontWeight: isNext ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            if (isNext && remaining != null)
              Text(
                remaining == 0 ? 'Now' : '$remaining min',
                style: TextStyle(
                  color: AppTheme.accentStrong,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
