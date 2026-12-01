import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Structure commune des onglets, avec la barre de navigation du bas.
class ScaffoldAvecNav extends StatelessWidget {
  const ScaffoldAvecNav({super.key, required this.navigationShell});

  /// Onglets fournis par le routeur.
  final StatefulNavigationShell navigationShell;

  void _allerA(int index) {
    // Toucher l'onglet actif ramène à son premier écran.
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _allerA,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Accueil',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_car_outlined),
            selectedIcon: Icon(Icons.directions_car),
            label: 'Trajets',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: 'Demande',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Carte',
          ),
        ],
      ),
    );
  }
}
