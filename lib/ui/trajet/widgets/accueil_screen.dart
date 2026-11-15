import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Écran d'accueil : point d'entrée vers les actions du conducteur et du passager.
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
              // push empile l'écran : le context.pop() de l'écran de publication revient ici.
              onPressed: () => context.push('/publier'),
              icon: const Icon(Icons.directions_car),
              label: const Text('Je conduis'),
            ),
            const SizedBox(height: 12),
            // Désactivé (onPressed: null) tant que l'étape passager n'existe pas.
            FilledButton.icon(
              onPressed: () => context.push('/demande'),
              icon: const Icon(Icons.search),
              label: const Text('Je cherche un trajet'),
            ),
            const SizedBox(height: 12),
            // Écran de vérification du développeur (adresses exactes visibles).
            TextButton.icon(
              onPressed: () => context.push('/trajets'),
              icon: const Icon(Icons.list),
              label: const Text('Trajets (test)'),
            ),
            TextButton.icon(
              onPressed: () => context.push('/carte-test'),
              icon: const Icon(Icons.map),
              label: const Text('Carte (test)'),
            ),
          ],
        ),
      ),
    );
  }
}