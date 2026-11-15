import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Ossature de l'application : affiche l'onglet courant et la barre de
/// navigation du bas. Material 3 met l'onglet actif en évidence (icône pleine
/// et libellé surligné) à partir de [selectedIndex].
class ScaffoldAvecNav extends StatelessWidget {
  const ScaffoldAvecNav({super.key, required this.navigationShell});

  /// Fournie par StatefulShellRoute : connaît l'onglet courant et sait en
  /// changer en gardant l'état de chacun.
  final StatefulNavigationShell navigationShell;

  void _allerA(int index) {
    // Retoucher l'onglet déjà actif le ramène à sa racine (ferme les écrans
    // empilés dans cet onglet).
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
