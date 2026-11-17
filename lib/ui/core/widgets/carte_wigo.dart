import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../themes/app_theme.dart';

/// Carte commune à tous les écrans : fond Mapbox, tracés et marqueurs.
/// Le [MapController] permet à l'écran de déplacer la caméra.
/// Sources : https://docs.fleaflet.dev/
///           https://docs.mapbox.com/api/maps/static-tiles/
class CarteWigo extends StatelessWidget {
  const CarteWigo({
    super.key,
    required this.controller,
    this.polylignes = const [],
    this.marqueurs = const [],
    this.centreInitial = victoriaville,
    this.zoomInitial = 11,
    this.onTap,
  });

  final MapController controller;
  final List<Polyline> polylignes;
  final List<Marker> marqueurs;
  final LatLng centreInitial;
  final double zoomInitial;
  final VoidCallback? onTap;

  static const victoriaville = LatLng(46.0553, -71.9568);
  static const _token = String.fromEnvironment('MAPBOX_TOKEN');

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: centreInitial,
        initialZoom: zoomInitial,
        onTap: onTap == null ? null : (_, _) => onTap!(),
      ),
      children: [
        TileLayer(
          urlTemplate:
              'https://api.mapbox.com/styles/v1/mapbox/streets-v12/tiles/256/{z}/{x}/{y}?access_token=$_token',
          userAgentPackageName: 'com.wigo.wigo',
        ),
        PolylineLayer(polylines: polylignes),
        MarkerLayer(markers: marqueurs),
      ],
    );
  }
}

/// Marqueurs de départ et d'arrivée, au style de la maquette.
abstract final class MarqueursWigo {
  /// Point de départ : pastille verte cerclée de blanc.
  static Marker depart(LatLng point) => Marker(
    point: point,
    width: 30,
    height: 30,
    child: Container(
      decoration: BoxDecoration(
        color: WigoCouleurs.vert,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
    ),
  );

  /// Destination : goutte bleu marine.
  static Marker arrivee(LatLng point) => Marker(
    point: point,
    width: 40,
    height: 40,
    alignment: Alignment.topCenter,
    child: const Icon(Icons.location_on, color: WigoCouleurs.marine, size: 40),
  );
}
