import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Onglet d'accueil : les deux actions principales. Les autres destinations
/// (Trajets, Demande, Carte) sont dans la barre du bas.
class AccueilScreen extends StatelessWidget {
  const AccueilScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wigo')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              // Formulaire plein écran, poussé par-dessus la barre.
              onPressed: () => context.push('/trajets/publier'),
              icon: const Icon(Icons.directions_car),
              label: const Text('Je conduis'),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              // Bascule sur l'onglet Demande.
              onPressed: () => context.go('/demande'),
              icon: const Icon(Icons.search),
              label: const Text('Je cherche un trajet'),
            ),
          ],
        ),
      ),
    );
  }
}
