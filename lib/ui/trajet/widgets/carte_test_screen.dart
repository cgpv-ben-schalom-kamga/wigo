import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

/// Écran temporaire : vérifie que le SDK Mapbox se construit et que la carte
/// s'affiche (jetons et configuration gradle en place). Le centrage sur
/// Victoriaville sera ajouté ensuite. À remplacer par les vraies cartes
/// chauffeur et passager.
class CarteTestScreen extends StatelessWidget {
  const CarteTestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Carte (test)')),
      body: MapWidget(key: const ValueKey('carte-test')),
    );
  }
}
