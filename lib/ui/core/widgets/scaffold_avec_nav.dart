import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Ossature de l'application : l'onglet courant et la barre du bas.
class ScaffoldAvecNav extends StatelessWidget {
  const ScaffoldAvecNav({super.key, required this.navigationShell});

  /// Fournie par le routeur : connaît l'onglet courant et sait en changer.
  final StatefulNavigationShell navigationShell;

  void _allerA(int index) {
    // Retoucher l'onglet actif ramène à sa racine (ferme les écrans empilés).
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
