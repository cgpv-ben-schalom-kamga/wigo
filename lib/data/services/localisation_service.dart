import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../domain/models/erreur_localisation.dart';

/// Accès à la position de l'appareil (permission comprise).
/// Source : https://pub.dev/packages/geolocator
class LocalisationService {
  /// Lit la position une seule fois.
  ///
  /// Demande la permission au moment de l'appel, pas au lancement de l'app.
  /// Lance une [ErreurLocalisation] si la lecture n'est pas possible.
  Future<({double lat, double lng})> positionActuelle() async {
    await _verifierPermission();
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return (lat: position.latitude, lng: position.longitude);
    } on TimeoutException {
      // Pas de position GPS à temps (intérieur, capteur froid) : on prend la
      // dernière position connue si elle existe.
      final derniere = await Geolocator.getLastKnownPosition();
      if (derniere != null) {
        return (lat: derniere.latitude, lng: derniere.longitude);
      }
      throw const ErreurLocalisation(CauseLocalisation.delai);
    }
  }

  /// Vérifie que la localisation est active et autorisée (demande la
  /// permission si besoin). Lance une [ErreurLocalisation] sinon.
  Future<void> _verifierPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const ErreurLocalisation(CauseLocalisation.serviceDesactive);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const ErreurLocalisation(CauseLocalisation.permissionRefusee);
    }
    if (permission == LocationPermission.deniedForever) {
      throw const ErreurLocalisation(
        CauseLocalisation.permissionRefuseeDefinitivement,
      );
    }
  }

  /// Positions successives pendant un trajet en cours : un relevé chaque
  /// fois que l'appareil a bougé d'au moins 15 m.
  Stream<({double lat, double lng})> fluxPositions() async* {
    await _verifierPermission();
    yield* Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 15,
      ),
    ).map((p) => (lat: p.latitude, lng: p.longitude));
  }

  /// Distance en mètres entre deux points.
  double distanceM(double lat1, double lng1, double lat2, double lng2) =>
      Geolocator.distanceBetween(lat1, lng1, lat2, lng2);

  /// Ouvre les paramètres de l'application (permission refusée pour de bon).
  Future<bool> ouvrirParametres() => Geolocator.openAppSettings();
}