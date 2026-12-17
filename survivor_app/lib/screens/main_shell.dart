import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/transport_state.dart';

import '../theme/app_theme.dart';
import 'favourites_screen.dart';
import 'home_screen.dart';
import 'menus_screen.dart';
import 'profile_screen.dart';
import 'transport_screen.dart';

/// Bottom-navigation container shown after login.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const _transportIndex = 1;
  static const _menusIndex = 2;

  late int _index = widget.initialIndex;
  late final TransportState _transportState;

  @override
  void initState() {
    super.initState();
    _transportState = TransportState();
    _transportState.load();
  }

  @override
  void dispose() {
    _transportState.dispose();
    super.dispose();
  }

  // Demo role until real authentication decides who is an admin.

  void _select(int i) {
    if (_index == i) return;

    ScaffoldMessenger.of(context).clearSnackBars();

    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      body: GradientBackground(
        child: IndexedStack(
          index: _index,
          children: [
            HomeScreen(
              userName: auth.name,
              transportState: _transportState,
              onSeeAllDepartures: () => _select(_transportIndex),
              onSeeFullMenus: () => _select(_menusIndex),
            ),
            TransportScreen(transportState: _transportState),
            const MenusScreen(),
            FavouritesScreen(transportState: _transportState),
            ProfileScreen(isAdmin: auth.isAdmin, onToggleRole: () {}),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Ana Sayfa',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_bus_outlined),
            selectedIcon: Icon(Icons.directions_bus),
            label: 'Ulaşım',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_outlined),
            selectedIcon: Icon(Icons.restaurant_menu),
            label: 'Menüler',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_outline),
            selectedIcon: Icon(Icons.favorite),
            label: 'Favoriler',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
