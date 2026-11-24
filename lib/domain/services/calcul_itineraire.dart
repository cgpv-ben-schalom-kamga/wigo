import '../models/lieu.dart';

/// Calcul d'itinéraire utilisé par le matching et les cartes.
///
/// Implémenté par [ItineraireService] (Mapbox Directions) ;
abstract interface class CalculItineraire {

  /// Durée en secondes entre deux points consécutifs.
  Future<List<int>> dureesSegments(List<Lieu> points);

  /// Points (latitude, longitude) qui dessinent la route passant par
  /// les points, pour l'afficher sur une carte.
  Future<List<({double lat, double lng})>> traceRoute(List<Lieu> points);
}
