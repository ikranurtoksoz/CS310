import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/mock_transport_data.dart';
import '../models/favourite_item.dart';
import '../models/meal.dart';
import '../models/route.dart';
import '../providers/admin_provider.dart';
import '../providers/auth_provider.dart';
import '../services/favorite_service.dart';
import '../services/favourites_store.dart';
import '../services/menu_repository.dart';
import '../theme/app_theme.dart';
import '../utils/departures.dart';
import '../widgets/app_widgets.dart';
import 'route_detail_screen.dart';

/// Landing tab: next departures for the favourite route and KM18, plus
/// today's menus, both read from Firestore (demo data until `routes` has any).
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.userName,
    required this.onSeeAllDepartures,
    required this.onSeeFullMenus,
  });

  final String userName;
  final VoidCallback onSeeAllDepartures;
  final VoidCallback onSeeFullMenus;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _campus = 'Sabanci University';
  static const _km18Key = 'Bus|KM18';

  final _favourites = FavouritesStore.instance;
  bool _reminderOn = false;
  DateTime _now = DateTime.now();
  Timer? _ticker;
  final Stream<List<Meal>> _meals = menuRepository.watchAll();
  List<TransportRoute> _routes = mockTransportRoutes;
  bool _live = false; // true when _routes come from Firestore

  @override
  void initState() {
    super.initState();
    // Rebuild when a route is starred or unstarred on another tab.
    FavoriteService.favorites.addListener(_onFavouritesChanged);
    _favourites.addListener(_onFavouritesChanged);
    // Refresh the countdowns every 20 s so the minute display never lags.
    _ticker = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    FavoriteService.favorites.removeListener(_onFavouritesChanged);
    _favourites.removeListener(_onFavouritesChanged);
    _ticker?.cancel();
    super.dispose();
  }

  String get _dayType =>
      _now.weekday >= DateTime.saturday ? 'Weekend' : 'Weekday';

  /// Today's departures from campus of the Firestore routes, or the demo
  /// routes while there are none.
  void _loadRoutes(AdminProvider admin) {
    final stored = admin.routes.where((r) => r.id.isNotEmpty);
    _live = stored.isNotEmpty;
    _routes = !_live
        ? mockTransportRoutes
        : [
            for (final r in stored)
              TransportRoute(
                id: r.id,
                name: r.name,
                origin: r.origin,
                destination: r.destination,
                dayType: _adminDayType,
                transportType: r.type,
                studentFare: r.studentFare,
                fullFare: r.fullFare,
                departureTimes: [
                  for (final e in admin.timetable)
                    if (e.routeId == r.id &&
                        e.outbound &&
                        e.dayType == _adminDayType)
                      e.time,
                ],
              ),
          ];
  }

  String get _today => _live ? _adminDayType : _dayType;

  /// "Kadıköy" and "Kadikoy" are the same place.
  static String _plain(String s) =>
      s.toLowerCase().replaceAll('ı', 'i').replaceAll('ö', 'o');

  /// Today's route leaving the campus for [routeKey], if any.
  TransportRoute? _fromCampus(String routeKey) {
    for (final r in _routes) {
      if (r.routeKey == routeKey &&
          r.origin == _campus &&
          r.dayType == _today) {
        return r;
      }
    }
    return null;
  }

  /// First route the user starred in Transport, else the route towards the
  /// default destination saved in Profile.
  TransportRoute? _favouriteRoute(String destination) {
    for (final key in FavoriteService.favorites.value) {
      final r = _fromCampus(key);
      if (r != null) return r;
    }
    for (final r in _routes) {
      if (r.origin == _campus &&
          _plain(r.destination) == _plain(destination) &&
          r.dayType == _today) {
        return r;
      }
    }
    return null;
  }

  /// Firestore uses Weekday / Saturday / Sunday, the demo routes Weekend.
  String get _adminDayType => switch (_now.weekday) {
    DateTime.saturday => 'Saturday',
    DateTime.sunday => 'Sunday',
    _ => 'Weekday',
  };

  /// The route's departure times, including ones added by an admin.
  List<String> _times(TransportRoute route, AdminProvider admin) => _live
      ? route.departureTimes
      : {
    ...route.departureTimes,
    for (final e in admin.timetable)
      if (e.routeName == route.name &&
          e.origin == route.origin &&
          e.dayType == _adminDayType)
        e.time,
  }.toList();

  /// A Firestore route without any stored departure (KM18's times come from
  /// the IETT API), which must not read as "no more departures".
  bool _unlisted(TransportRoute route, AdminProvider admin) =>
      _live && !admin.timetable.any((e) => e.routeId == route.id);

  Widget _departures(TransportRoute route, AdminProvider admin) =>
      _unlisted(route, admin)
      ? const Text('Times are not listed here yet')
      : _countdown(_times(route, admin));

  void _onFavouritesChanged() {
    if (mounted) setState(() {});
  }

  String _nextLine(List<String> times) {
    final next = nextDepartures(times, _now);
    if (next.isEmpty) return 'No more departures today';
    final first = next.first;
    final then = next.length > 1 ? '   then ${next[1].label}' : '';
    return 'Next: ${first.label} (${formatMinutes(first.minutesAway)})$then';
  }

  /// Highlights a countdown that is under 10 minutes away.
  bool _isSoon(List<String> times) {
    final next = nextDepartures(times, _now, count: 1);
    return next.isNotEmpty && next.first.minutesAway < 10;
  }

  String get _greeting {
    final h = _now.hour;
    if (h < 12) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
  }

  String _stamp(DateTime d) =>
      '${d.day}.${d.month}.${d.year} '
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  static String _locationId(DiningLocation loc) => 'location:${loc.name}';

  /// Adds or removes a dining location in the shared Favourites list.
  void _toggleLocation(DiningLocation loc) {
    final id = _locationId(loc);
    final saved = _favourites.contains(id);
    if (saved) {
      _favourites.remove(id);
    } else {
      _favourites.add(
        FavouriteItem(
          id: id,
          // The Favourites screen lists dining items under the meal kind.
          kind: FavouriteKind.meal,
          title: loc.label,
          subtitle: 'Yemek yeri',
        ),
      );
    }
    _snack(
      saved
          ? '${loc.label} favorilerden çıkarıldı'
          : '${loc.label} favorilere eklendi',
    );
  }

  /// The detail screen still reads demo data, so live routes open the
  /// Transport tab instead.
  void _openRoute(TransportRoute r) => _live
      ? widget.onSeeAllDepartures()
      : Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => RouteDetailScreen(route: r)),
        );

  Widget _countdown(List<String> times) => Text(
    _nextLine(times),
    style: TextStyle(
      fontSize: 14,
      fontWeight: _isSoon(times) ? FontWeight.w700 : FontWeight.normal,
      color: _isSoon(times) ? AppTheme.accentStrong : null,
    ),
  );

  /// "Tost, Ayran · from 60 TL" for one dining location today.
  String _mealSummary(List<Meal> meals) {
    final names = meals.take(2).map((m) => m.name).join(', ');
    final prices = meals.map((m) => m.priceTl).whereType<double>();
    final from = prices.isEmpty
        ? ''
        : ' · from ${prices.reduce((a, b) => a < b ? a : b).round()} TL';
    return '$names$from';
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Meal>>(
    stream: _meals,
    builder: (context, snapshot) => _page(context, snapshot.data ?? const []),
  );

  Widget _page(BuildContext context, List<Meal> meals) {
    final admin = context.watch<AdminProvider>();
    final destination = context.select<AuthProvider, String?>(
      (a) => a.appUser?.defaultDestination,
    );
    _loadRoutes(admin);
    final fav = _favouriteRoute(destination ?? 'Kadikoy');
    final km18 = _fromCampus(_km18Key);

    final todays = meals
        .where((m) => m.servedToday && m.servedOn(_now))
        .toList();
    final byLocation = {
      for (final loc in DiningLocation.values)
        loc: todays.where((m) => m.location == loc).toList(),
    }..removeWhere((_, meals) => meals.isEmpty);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('SUrvivor'),
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        children: [
          Text(
            '$_greeting, ${widget.userName}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          if (admin.entries.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Last updated: ${_stamp(admin.entries.first.updatedAt)}',
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (admin.loading) const LinearProgressIndicator(),
          if (admin.error != null)
            InfoCard(
              onTap: admin.load,
              child: Text('${admin.error}. Tap to retry.'),
            ),
          if (fav != null)
            InfoCard(
              onTap: () => _openRoute(fav),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'FAVOURITE ROUTE',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          setState(() => _reminderOn = !_reminderOn);
                          final next = nextDepartures(
                            _times(fav, admin),
                            _now,
                            count: 1,
                          );
                          _snack(
                            _reminderOn && next.isNotEmpty
                                ? 'Reminder set for ${next.first.label}'
                                : 'Reminder removed',
                          );
                        },
                        child: Icon(
                          _reminderOn
                              ? Icons.notifications_active
                              : Icons.notifications_none,
                          size: 20,
                          color: _reminderOn
                              ? AppTheme.accentStrong
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${fav.name} → ${fav.destination}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _departures(fav, admin),
                ],
              ),
            ),
          if (km18 != null)
            InfoCard(
              onTap: widget.onSeeAllDepartures,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'KM18 · FROM SABANCI',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  _departures(km18, admin),
                ],
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'Today at campus',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          if (byLocation.isEmpty)
            const InfoCard(child: Text('No menus published for today')),
          for (final e in byLocation.entries)
            InfoCard(
              onTap: widget.onSeeFullMenus,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.key.label,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _mealSummary(e.value),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => _toggleLocation(e.key),
                    child: Icon(
                      _favourites.contains(_locationId(e.key))
                          ? Icons.star
                          : Icons.star_border,
                      size: 20,
                      color: _favourites.contains(_locationId(e.key))
                          ? AppTheme.accentStrong
                          : AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ActionButton(
            label: 'See all departures',
            onPressed: widget.onSeeAllDepartures,
          ),
          const SizedBox(height: 12),
          ActionButton(
            label: 'See full menus',
            onPressed: widget.onSeeFullMenus,
          ),
        ],
      ),
    );
  }
}
