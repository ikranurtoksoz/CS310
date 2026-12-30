import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../models/route.dart';
import '../utils/transport_fare.dart';
import '../providers/transport_provider.dart';
import '../services/favorite_service.dart';
import '../utils/transport_day.dart';
import '../services/transport_reminder_service.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class RouteDetailScreen extends StatefulWidget {
  final TransportRoute route;
  final TransportProvider? provider;

  const RouteDetailScreen({super.key, required this.route, this.provider});

  @override
  State<RouteDetailScreen> createState() => _RouteDetailScreenState();
}

class _RouteDetailScreenState extends State<RouteDetailScreen> {
  late String selectedDay;
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();

    selectedDay = widget.route.dayType == TransportDay.weekend
        ? TransportDay.saturday
        : widget.route.dayType;

    widget.provider?.addListener(_onRoutesChanged);
    _loadFavorites();

    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _loadFavorites() async {
    try {
      await FavoriteService.ensureLoaded();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load favorites.')),
      );
    }
  }

  Future<void> _toggleFavorite() async {
    try {
      await FavoriteService.toggleFavorite(widget.route.routeKey);

      if (!mounted) return;

      final saved = FavoriteService.isFavorite(widget.route.routeKey);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            FavoriteService.hasPendingSync
                ? (saved
                      ? 'Favorite saved locally. Sync pending.'
                      : 'Favorite removed locally. Sync pending.')
                : (saved ? 'Added to favorites' : 'Removed from favorites'),
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save favorite. Please try again.'),
        ),
      );
    }
  }

  void _onRoutesChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    widget.provider?.removeListener(_onRoutesChanged);
    super.dispose();
  }

  int _minutesOfDay(String time) {
    final parts = time.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  int? _minutesUntil(String time) {
    final now = TimeOfDay.now();

    final difference = _minutesOfDay(time) - (now.hour * 60 + now.minute);

    return difference >= 0 ? difference : null;
  }

  Future<void> _reminderSheet(String departureTime, String from) async {
    final service = TransportReminderService.instance;

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;

      if (uid == null) {
        throw StateError('Please sign in to set a reminder.');
      }

      final date = await service.todayDate();

      final id = TransportReminderService.reminderId(
        userId: uid,
        routeKey: widget.route.routeKey,
        origin: from,
        departureTime: departureTime,
        date: date,
      );

      final alreadyScheduled = await service.isScheduled(id);

      if (!mounted) return;

      int selectedMinutes = 5;

      final choice = await showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => StatefulBuilder(
          builder: (innerContext, setSheetState) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reminder for $departureTime',
                    style: Theme.of(innerContext).textTheme.titleLarge,
                  ),
                  Text('From: $from'),
                  const SizedBox(height: 12),
                  if (alreadyScheduled)
                    const Text('A reminder is already scheduled.'),
                  if (kIsWeb)
                    const Text('Keep this app open to receive your reminder.'),
                  const SizedBox(height: 8),
                  for (final minutes in [5, 10, 15])
                    ListTile(
                      title: Text('$minutes minutes before'),
                      leading: Icon(
                        selectedMinutes == minutes
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                      ),
                      onTap: () =>
                          setSheetState(() => selectedMinutes = minutes),
                    ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () =>
                          Navigator.pop(sheetContext, selectedMinutes),
                      child: Text(
                        alreadyScheduled ? 'Update reminder' : 'Set reminder',
                      ),
                    ),
                  ),
                  if (alreadyScheduled)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetContext, 0),
                        child: const Text('Cancel reminder'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );

      if (choice == null || !mounted) return;

      if (FirebaseAuth.instance.currentUser?.uid != uid) {
        throw StateError('Your account has changed.');
      }

      if (await service.todayDate() != date) {
        throw StateError('The departure date has changed.');
      }

      if (choice == 0) {
        await service.cancel(id);
      } else {
        await service.schedule(
          id: id,
          routeName: widget.route.name,
          origin: from,
          departureTime: departureTime,
          minutesBefore: choice,
        );

        if (FirebaseAuth.instance.currentUser?.uid != uid) {
          await service.cancel(id);
          return;
        }
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            choice == 0
                ? 'Reminder cancelled.'
                : kIsWeb
                ? 'Reminder set for $choice minutes before '
                      '$departureTime. Keep the app open.'
                : 'Reminder set for $choice minutes before '
                      '$departureTime.',
          ),
        ),
      );

      setState(() {});
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not manage reminder: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;

    final sameRoute = (provider?.routes ?? <TransportRoute>[widget.route])
        .where(
          (r) =>
              r.routeKey == widget.route.routeKey &&
              TransportDay.matches(r.dayType, selectedDay),
        )
        .toList();

    final origins = sameRoute.map((r) => r.origin).toSet().toList()..sort();

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(widget.route.name),
        actions: [
          if (provider != null)
            IconButton(
              tooltip: 'Refresh schedules',
              onPressed: provider.isLoading ? null : () => provider.refresh(),
              icon: const Icon(Icons.refresh),
            ),
          ValueListenableBuilder<Set<String>>(
            valueListenable: FavoriteService.favorites,
            builder: (context, favorites, _) {
              final saved = favorites.contains(widget.route.routeKey);

              return IconButton(
                tooltip: saved ? 'Remove favorite' : 'Add favorite',
                icon: Icon(
                  saved ? Icons.favorite : Icons.favorite_border,
                  color: saved ? AppTheme.accentStrong : AppTheme.coolGray,
                ),
                onPressed: _toggleFavorite,
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Route details',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text('${widget.route.transportType} · ${widget.route.name}'),
          Text(
            formatTransportFare(
              (provider?.routes ?? <TransportRoute>[])
                      .where((r) => r.routeKey == widget.route.routeKey)
                      .firstOrNull ??
                  widget.route,
            ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: TransportDay.weekday,
                label: Text('Weekday'),
              ),
              ButtonSegment(value: TransportDay.saturday, label: Text('Sat')),
              ButtonSegment(value: TransportDay.sunday, label: Text('Sun')),
            ],
            selected: {selectedDay},
            onSelectionChanged: (values) =>
                setState(() => selectedDay = values.first),
          ),
          const SizedBox(height: 20),

          if (provider?.isLoading == true)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (provider?.hasError == true)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(Icons.cloud_off_outlined, size: 40),
                  const SizedBox(height: 12),
                  Text(provider!.error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () => provider.refresh(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            )
          else if (sameRoute.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'No departures available for this day.',
                textAlign: TextAlign.center,
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = [
                  for (final from in origins)
                    _directionColumn(
                      from,
                      sameRoute.where((r) => r.origin == from).toList(),
                    ),
                ];

                if (constraints.maxWidth < 540) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final column in columns)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: column,
                        ),
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final column in columns)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: column,
                        ),
                      ),
                  ],
                );
              },
            ),

          const SizedBox(height: 16),
          Text(
            provider == null
                ? 'Only the selected route is available. '
                      'Open Transportation for current schedules.'
                : 'Verify departure times with the transport '
                      'operator before travelling. '
                      'Reminders are available for upcoming departures. '
                      'Keep the app open when using web reminders.',
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _directionColumn(String from, List<TransportRoute> routes) {
    final times = routes.expand((r) => r.departureTimes).toSet().toList()
      ..sort();

    final destinations = routes.map((r) => r.destination).toSet().join(', ');

    final isToday = TransportDay.isToday(selectedDay);

    final nextTimes = isToday
        ? times.where((time) => _minutesUntil(time) != null).toList()
        : <String>[];

    final next = nextTimes.isEmpty ? null : nextTimes.first;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'From: $from',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'To: $destinations',
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 8),

            if (times.isEmpty) const Text('No departures'),

            for (final time in times)
              Opacity(
                opacity: isToday && _minutesUntil(time) == null ? 0.35 : 1,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    time,
                    style: TextStyle(
                      color: isToday && time == next
                          ? AppTheme.accentStrong
                          : null,
                      fontWeight: isToday && time == next
                          ? FontWeight.bold
                          : null,
                    ),
                  ),
                  subtitle: isToday && time == next
                      ? Text(
                          _minutesUntil(time) == 0
                              ? 'Leaving now'
                              : '${_minutesUntil(time)} minutes left',
                          style: const TextStyle(
                            color: AppTheme.accentStrong,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : null,
                  trailing: IconButton(
                    tooltip: 'Set reminder',
                    icon: const Icon(Icons.notifications_none),
                    onPressed: isToday && _minutesUntil(time) != null
                        ? () => _reminderSheet(time, from)
                        : null,
                  ),
                ),
              ),

            if (isToday && next == null && times.isNotEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'No more departures today.',
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
