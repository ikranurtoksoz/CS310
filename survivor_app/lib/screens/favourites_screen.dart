import 'package:flutter/material.dart';

import '../models/favourite_item.dart';
import '../models/meal.dart';
import '../models/route.dart';
import '../providers/transport_state.dart';
import '../providers/transport_provider.dart';
import '../utils/transport_day.dart';
import '../services/favorite_service.dart';
import '../services/favourites_store.dart';
import '../services/menu_repository.dart';
import 'route_detail_screen.dart';
import '../widgets/meal_card.dart';
import '../widgets/transport_announcement_card.dart';

class FavouritesScreen extends StatefulWidget {
  const FavouritesScreen({super.key, this.transportState});

  final TransportState? transportState;

  @override
  State<FavouritesScreen> createState() => _FavouritesScreenState();
}

class _FavouritesScreenState extends State<FavouritesScreen> {
  late final TransportState _transportState;
  late final bool _ownsTransportState;

  @override
  void initState() {
    super.initState();
    _ownsTransportState = widget.transportState == null;
    _transportState = widget.transportState ?? TransportState();

    if (_ownsTransportState) {
      _transportState.load();
      _transportState.announcements.loadAnnouncements();
    }

    _loadRouteFavorites();
  }

  Future<void> _loadRouteFavorites() async {
    try {
      await FavoriteService.ensureLoaded();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load route favorites.')),
      );
    }
  }

  @override
  void dispose() {
    if (_ownsTransportState) {
      _transportState.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = FavouritesStore.instance;
    // Loads saved meals once; the ListenableBuilder rebuilds when done.
    store.ensureLoaded();
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Favourites')),
      body: StreamBuilder<List<Meal>>(
        stream: menuRepository.watchAll(),
        builder: (context, menu) => ListenableBuilder(
          listenable: Listenable.merge([
            store,
            FavoriteService.favorites,
            FavoriteService.syncError,
            _transportState.bus,
            _transportState.shuttle,
          ]),
          builder: (context, _) {
            final mealsById = {
              for (final m in menu.data ?? const <Meal>[])
                FavouritesStore.mealId(m): m,
            };
            final routeKeys = FavoriteService.favorites.value;
            final byKey = <String, TransportRoute>{};
            final allRoutes = [
              ..._transportState.bus.routes,
              ..._transportState.shuttle.routes,
            ];

            for (final r in allRoutes) {
              if (!routeKeys.contains(r.routeKey)) continue;

              final existing = byKey[r.routeKey];

              if (existing == null ||
                  (TransportDay.isToday(r.dayType) &&
                      !TransportDay.isToday(existing.dayType))) {
                byKey[r.routeKey] = r;
              }
            }

            final routes = byKey.values.toList();
            final loading =
                _transportState.bus.isLoading ||
                _transportState.shuttle.isLoading;
            final hasError =
                _transportState.bus.hasError ||
                _transportState.shuttle.hasError;
            final meals = store.meals;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _SectionHeader('Routes', routes.length),
                if (FavoriteService.syncError.value != null)
                  Text(
                    FavoriteService.syncError.value!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (loading && routeKeys.isNotEmpty)
                  const LinearProgressIndicator(),
                if (hasError && routeKeys.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      if (_transportState.bus.hasError) {
                        _transportState.bus.refresh();
                      }
                      if (_transportState.shuttle.hasError) {
                        _transportState.shuttle.refresh();
                      }
                    },
                    child: const Text('Could not load some routes. Retry'),
                  ),
                if (!loading &&
                    !hasError &&
                    routeKeys.isNotEmpty &&
                    routes.isEmpty)
                  const _EmptyHint('Saved routes are currently unavailable.'),
                if (routeKeys.isEmpty)
                  const _EmptyHint('Tap the heart on a route to save it.'),
                for (final r in routes)
                  _RouteCard(
                    route: r,
                    provider: r.transportType == 'Shuttle'
                        ? _transportState.shuttle
                        : _transportState.bus,
                  ),
                const SizedBox(height: 16),
                if (routeKeys.contains('Bus|KM18'))
                  TransportAnnouncementCard(
                    provider: _transportState.announcements,
                  ),
                const SizedBox(height: 16),
                _SectionHeader('Meals', meals.length),
                if (meals.isEmpty)
                  const _EmptyHint('Favourite a meal on the Menus screen.'),
                for (final m in meals)
                  _FavouriteCard(item: m, meal: mealsById[m.id]),
                const SizedBox(height: 24),
                const _OfflineNote(),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, this.count);
  final String title;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(
      '$title ($count)',
      style: Theme.of(context).textTheme.titleMedium,
    ),
  );
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}

class _FavouriteCard extends StatelessWidget {
  const _FavouriteCard({required this.item, this.meal});
  final FavouriteItem item;

  /// Current menu entry for this favourite, if it is still on the menu.
  final Meal? meal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = FavouritesStore.instance;
    // Availability is computed for today; the saved text is only a fallback.
    final servedToday = meal?.servedOn(DateTime.now());
    final subtitle = servedToday == null
        ? item.subtitle
        : (servedToday ? 'Available today!' : 'Not today');
    final highlight = servedToday ?? item.highlight;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        leading: item.kind == FavouriteKind.route
            ? CircleAvatar(
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(
                  Icons.directions_bus_rounded,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              )
            : ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CategoryTile(
                  category: item.category ?? 'Main Course',
                  size: 48,
                ),
              ),
        title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: highlight ? TextStyle(color: theme.colorScheme.primary) : null,
        ),
        trailing: IconButton(
          tooltip: 'Remove',
          icon: const Icon(Icons.close),
          onPressed: () {
            store.remove(item.id);
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text('${item.title} removed'),
                  action: SnackBarAction(
                    label: 'Undo',
                    onPressed: () => store.add(item),
                  ),
                ),
              );
          },
        ),
      ),
    );
  }
}

class _OfflineNote extends StatelessWidget {
  const _OfflineNote();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'Stored on your device – works offline;\nsynced to your account when you sign in.',
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall,
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({required this.route, required this.provider});

  final TransportRoute route;
  final TransportProvider provider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primaryContainer,
          child: Icon(
            Icons.directions_bus_rounded,
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        title: Text(route.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${route.origin} ↔ ${route.destination}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => RouteDetailScreen(route: route, provider: provider),
          ),
        ),
        trailing: IconButton(
          tooltip: 'Remove',
          icon: const Icon(Icons.close),
          onPressed: () {
            FavoriteService.toggleFavorite(route.routeKey);
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text('${route.name} removed'),
                  action: SnackBarAction(
                    label: 'Undo',
                    onPressed: () =>
                        FavoriteService.toggleFavorite(route.routeKey),
                  ),
                ),
              );
          },
        ),
      ),
    );
  }
}
