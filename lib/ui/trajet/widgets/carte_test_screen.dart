import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Écran temporaire : vérifie que la carte s'affiche (flutter_map + tuiles
/// Mapbox). À remplacer par les vraies cartes chauffeur et passager.
class CarteTestScreen extends StatelessWidget {
  const CarteTestScreen({super.key});

  /// Jeton public Mapbox (pk.), lu depuis env.json
  /// (--dart-define-from-file=env.json).
  static const _token = String.fromEnvironment('MAPBOX_TOKEN');

  @override
  Widget build(BuildContext context) {
    const victoriaville = LatLng(46.0553, -71.9568);
    return Scaffold(
      appBar: AppBar(title: const Text('Carte (test)')),
      body: FlutterMap(
        options: const MapOptions(
          initialCenter: victoriaville,
          initialZoom: 12,
        ),
        children: [
          // Fond de carte : tuiles raster Mapbox (style Streets).
          TileLayer(
            urlTemplate:
                'https://api.mapbox.com/styles/v1/mapbox/streets-v12/tiles/256/{z}/{x}/{y}?access_token=$_token',
            userAgentPackageName: 'com.wigo.wigo',
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: victoriaville,
                width: 40,
                height: 40,
                child: const Icon(
                  Icons.location_on,
                  color: Colors.red,
                  size: 40,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
