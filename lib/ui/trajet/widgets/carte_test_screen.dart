import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

/// Écran temporaire : vérifie que le SDK Mapbox se construit et que la carte
/// s'affiche (jetons et configuration gradle en place). À remplacer ensuite
/// par les vraies cartes chauffeur et passager.
class CarteTestScreen extends StatelessWidget {
  const CarteTestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Carte (test)')),
      body: MapWidget(
        key: const ValueKey('carte-test'),
        // Centre la vue sur la région de Victoriaville au démarrage.
        cameraOptions: CameraOptions(
          center: Point(coordinates: Position(-71.96, 46.06)),
          zoom: 11.0,
        ),
      ),
    );
  }
}
